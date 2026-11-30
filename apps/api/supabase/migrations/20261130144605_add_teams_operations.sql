-- Teams: create, invite-code join, list, get-by-id.
-- See .scratch/bingoquest-app/issues/04-teams-api.md for the ticket this implements.

-- ============================================================================
-- Tighten teams RLS: the init migration (01) allowed any authenticated user to
-- read any team, to support an invite-code lookup before the reader is a
-- member. That lookup now happens inside join_team_by_invite_code, which is
-- SECURITY DEFINER and so doesn't depend on this policy - freeing it up to
-- require membership, per this ticket's "Get Team by ID ... (enforced by RLS)".
-- ============================================================================

drop policy teams_select on public.teams;

create policy teams_select on public.teams
  for select to authenticated using (public.is_team_member(id, auth.uid()));

-- ============================================================================
-- Make invite_code uniqueness case-insensitive, matching the case-insensitive
-- lookup in join_team_by_invite_code below. Without this, two codes differing
-- only by case could both exist, and the lookup's `select into strict` would
-- throw an unhandled "too many rows" on a genuine duplicate instead of the
-- clean "no team found" error this ticket's acceptance criteria require.
-- Currently unreachable (generate_invite_code only emits uppercase), but the
-- lookup explicitly supports case-insensitive input, so the constraint should
-- actually guarantee what the lookup assumes.
-- ============================================================================

alter table public.teams drop constraint teams_invite_code_key;

create unique index teams_invite_code_key on public.teams (upper(invite_code));

-- ============================================================================
-- Invite code generation
-- ============================================================================

-- Format is 4 alphanumeric chars + "-" + 4 alphanumeric chars (e.g. BQST-4X7K),
-- matching CONTEXT.md's glossary and the ticket's own example - not the
-- ticket's prose ("4 uppercase alpha chars"), which contradicts both.
create function public.generate_invite_code()
returns text
language plpgsql
as $$
declare
  _alphabet text := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  _code text := '';
  _i int;
begin
  for _i in 1..8 loop
    if _i = 5 then
      _code := _code || '-';
    end if;
    _code := _code || substr(_alphabet, floor(random() * length(_alphabet))::int + 1, 1);
  end loop;

  return _code;
end;
$$;

-- ============================================================================
-- Create Team
-- ============================================================================

-- SECURITY DEFINER: not for privilege escalation (both writes below are already
-- scoped to auth.uid(), which teams_insert_self_as_leader and
-- team_memberships_insert_self already permit under SECURITY INVOKER) but
-- because Postgres filters an INSERT's RETURNING clause through the table's
-- SELECT policy, and the leader isn't a Team member yet at the instant this
-- inserts the team row - that membership is the very next statement. Bypassing
-- RLS here just avoids that ordering trap; the writes themselves are unchanged.
create function public.create_team(_name text)
returns public.teams
language plpgsql
security definer
set search_path = public
as $$
declare
  _team public.teams;
  _attempts int := 0;
begin
  loop
    _attempts := _attempts + 1;
    if _attempts > 10 then
      raise exception 'Could not generate a unique invite code after % attempts', _attempts - 1;
    end if;

    begin
      insert into public.teams (name, invite_code, leader_id)
      values (_name, public.generate_invite_code(), auth.uid())
      returning * into _team;
      exit;
    exception when unique_violation then
      -- invite_code collision; loop around and try a new code
    end;
  end loop;

  insert into public.team_memberships (team_id, member_id)
  values (_team.id, auth.uid());

  return _team;
end;
$$;

-- ============================================================================
-- Join Team by Invite Code
-- ============================================================================

-- SECURITY DEFINER: a joining user isn't a Team member yet, so this looks up
-- the Team by code independently of the (now membership-gated) teams_select
-- policy. The only write this performs is the caller's own membership row
-- (member_id is always auth.uid(), never caller-supplied), so bypassing RLS
-- here doesn't let a caller act as anyone else.
create function public.join_team_by_invite_code(_invite_code text)
returns public.teams
language plpgsql
security definer
set search_path = public
as $$
declare
  _team public.teams;
begin
  begin
    select * into strict _team
    from public.teams
    where upper(invite_code) = upper(_invite_code);
  exception when no_data_found then
    raise exception 'No Team found for invite code %', _invite_code;
  end;

  insert into public.team_memberships (team_id, member_id)
  values (_team.id, auth.uid())
  on conflict (team_id, member_id) do nothing;

  return _team;
end;
$$;

-- ============================================================================
-- List My Teams
-- ============================================================================

create function public.list_my_teams()
returns table (
  id uuid,
  name text,
  invite_code text,
  leader_id uuid,
  member_count bigint,
  has_active_or_ready_game boolean
)
language sql
security invoker
stable
as $$
  select
    t.id,
    t.name,
    t.invite_code,
    t.leader_id,
    (
      select count(*) from public.team_memberships tm2 where tm2.team_id = t.id
    ) as member_count,
    exists (
      select 1 from public.games g
      where g.team_id = t.id and g.state in ('active', 'ready')
    ) as has_active_or_ready_game
  from public.teams t
  join public.team_memberships tm on tm.team_id = t.id and tm.member_id = auth.uid();
$$;

-- ============================================================================
-- Get Team by ID
-- ============================================================================

-- RLS-dependent (SECURITY INVOKER + stable): the tightened teams_select policy
-- above is what actually makes this member-only, per this ticket's "(enforced
-- by RLS)". A non-member and a nonexistent id produce the same "Team not
-- found" error, deliberately not distinguishing the two.
create function public.get_team_by_id(_team_id uuid)
returns jsonb
language plpgsql
security invoker
stable
as $$
declare
  _result jsonb;
begin
  select jsonb_build_object(
    'id', t.id,
    'name', t.name,
    'invite_code', t.invite_code,
    'leader_id', t.leader_id,
    'members', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', p.id,
        'display_name', p.display_name,
        'avatar_url', p.avatar_url
      ))
      from public.team_memberships tm
      join public.profiles p on p.id = tm.member_id
      where tm.team_id = t.id
    ), '[]'::jsonb),
    'active_game', (
      select jsonb_build_object(
        'id', g.id,
        'name', g.name,
        'state', g.state,
        'board_size', g.board_size,
        'start_date', g.start_date,
        'end_date', g.end_date
      )
      from public.games g
      where g.team_id = t.id and g.state in ('active', 'ready')
      order by g.created_at desc
      limit 1
    )
  )
  into _result
  from public.teams t
  where t.id = _team_id;

  if _result is null then
    raise exception 'Team not found: %', _team_id;
  end if;

  return _result;
end;
$$;
