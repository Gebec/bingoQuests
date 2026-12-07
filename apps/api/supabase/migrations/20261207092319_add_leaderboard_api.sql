-- Leaderboard API: Game Leaderboard, All Time Leaderboard. Read-only, no new writes.
-- See .scratch/bingoquest-app/issues/10-leaderboard-api.md for the ticket this implements.

-- ============================================================================
-- Following ADR 0001: both operations are pure reads over existing
-- RLS-protected tables plus the detect_member_bingo_lines/member_score
-- helpers (ticket 08), which already take an explicit _member_id rather than
-- relying on auth.uid() internally for exactly this reuse - see that
-- migration's own comment. No Edge Function needed: nothing here makes an
-- external call.
-- ============================================================================

-- ============================================================================
-- Game Leaderboard
-- ============================================================================

-- SECURITY INVOKER + stable. The initial Game lookup relies on
-- games_select_team_member RLS (ticket 01): a non-member's call fails at
-- "Game not found" before reaching any real data, the same non-distinguishing
-- error get_team_by_id/get_board (tickets 04/06) use, and the ticket's own
-- "A user outside the Team cannot fetch the Leaderboard (RLS check)". The
-- member_games CTE below additionally depends on team_memberships_select RLS
-- (ticket 01, member-only) to avoid a second explicit check for the same
-- thing.
--
-- Every Team Member appears exactly once, left-joined against that Member's
-- Completions for this Game, so "a Member with zero Completions appears at
-- the bottom (not missing)" is true by construction rather than by a
-- coincidence of ordering: their points are 0 (member_score of zero
-- Completions), and ranking by points desc already sorts them last without
-- needing a special case.
--
-- Ties are broken by earliest last-Completion timestamp (earlier = higher
-- rank), per the ticket; a Member with no Completions has a null
-- last_completed_at, ordered after every real timestamp via the
-- `(last_completed_at is null) asc` key - though this is unreachable in
-- practice for an actual tie, since 0 Completions always means 0 points,
-- which a Member with any Completions already outranks on points alone.
--
-- bingo_count and points both call detect_member_bingo_lines a second time
-- (points, via member_score, computes it internally) rather than computing
-- the line count once and re-deriving the score formula here - a small
-- amount of duplicate work for a Board this size (comfortably inside the
-- ticket's 500ms/10-Member budget), traded for reusing the two tested
-- functions directly instead of a third copy of the scoring rule.
create function public.game_leaderboard(_game_id uuid)
returns jsonb
language plpgsql
security invoker
stable
as $$
declare
  _team_id uuid;
  _result jsonb;
begin
  select team_id into _team_id from public.games where id = _game_id;
  if _team_id is null then
    raise exception 'Game not found: %', _game_id;
  end if;

  with member_games as (
    select
      p.id as member_id,
      p.display_name,
      p.avatar_url,
      coalesce(c.completed_cell_count, 0) as completed_cell_count,
      jsonb_array_length(public.detect_member_bingo_lines(_game_id, p.id)) as bingo_count,
      public.member_score(_game_id, p.id) as points,
      c.last_completed_at
    from public.team_memberships tm
    join public.profiles p on p.id = tm.member_id
    left join (
      select member_id, count(*) as completed_cell_count, max(completed_at) as last_completed_at
      from public.completions
      where game_id = _game_id
      group by member_id
    ) c on c.member_id = p.id
    where tm.team_id = _team_id
  ),
  ranked as (
    select
      row_number() over (
        order by points desc, (last_completed_at is null) asc, last_completed_at asc
      ) as rank,
      member_id, display_name, avatar_url, points, bingo_count, completed_cell_count
    from member_games
  )
  select jsonb_build_object(
    'game_id', _game_id,
    'leaderboard', coalesce(jsonb_agg(
      jsonb_build_object(
        'rank', rank,
        'member', jsonb_build_object(
          'id', member_id,
          'display_name', display_name,
          'avatar_url', avatar_url
        ),
        'points', points,
        'bingo_count', bingo_count,
        'completed_cell_count', completed_cell_count
      ) order by rank
    ), '[]'::jsonb)
  )
  into _result
  from ranked;

  return _result;
end;
$$;

-- ============================================================================
-- All Time Leaderboard
-- ============================================================================

-- SECURITY INVOKER + stable, same non-member-fails-at-"not found" shape as
-- game_leaderboard above: teams_select RLS (tightened to member-only in
-- add_teams_operations) hides the Team itself from a non-member, and
-- team_memberships_select RLS does the same for the roster the CTE below
-- joins against.
--
-- Every Team Member appears exactly once (same reasoning as
-- game_leaderboard: left join, not inner, so a Member who hasn't played any
-- Game in the Team yet still shows up at 0/0 rather than being dropped), with
-- total_points summed via member_score across every Game in the Team
-- (ended Games included - member_score takes no state and runs on the stored
-- Completions regardless of the Game's current state).
--
-- games_played counts Games where member_score > 0 rather than joining
-- completions directly: a Completion always scores at least 1 point (the
-- +1/Cell rule has no zero case), so "scored in this Game" and "has >= 1
-- Completion in this Game" are the same condition - this reuses member_score
-- instead of a second, parallel query against completions.
--
-- No tie-break rule is specified for this view (unlike Game Leaderboard); rank
-- still breaks ties on member_id purely for a deterministic result across
-- repeated calls, not because the ticket requires a particular order among
-- equal totals.
create function public.all_time_leaderboard(_team_id uuid)
returns jsonb
language plpgsql
security invoker
stable
as $$
declare
  _team_check uuid;
  _result jsonb;
begin
  select id into _team_check from public.teams where id = _team_id;
  if _team_check is null then
    raise exception 'Team not found: %', _team_id;
  end if;

  with member_games as (
    select
      tm.member_id,
      g.id as game_id,
      public.member_score(g.id, tm.member_id) as points
    from public.team_memberships tm
    join public.games g on g.team_id = tm.team_id
    where tm.team_id = _team_id
  ),
  member_totals as (
    select
      tm.member_id,
      p.display_name,
      p.avatar_url,
      coalesce(sum(mg.points), 0)::int as total_points,
      coalesce(count(*) filter (where mg.points > 0), 0) as games_played
    from public.team_memberships tm
    join public.profiles p on p.id = tm.member_id
    left join member_games mg on mg.member_id = tm.member_id
    where tm.team_id = _team_id
    group by tm.member_id, p.display_name, p.avatar_url
  ),
  ranked as (
    select
      row_number() over (order by total_points desc, member_id) as rank,
      member_id, display_name, avatar_url, total_points, games_played
    from member_totals
  )
  select jsonb_build_object(
    'team_id', _team_id,
    'leaderboard', coalesce(jsonb_agg(
      jsonb_build_object(
        'rank', rank,
        'member', jsonb_build_object(
          'id', member_id,
          'display_name', display_name,
          'avatar_url', avatar_url
        ),
        'total_points', total_points,
        'games_played', games_played
      ) order by rank
    ), '[]'::jsonb)
  )
  into _result
  from ranked;

  return _result;
end;
$$;
