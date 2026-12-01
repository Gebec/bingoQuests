-- Completions API: submit, and the scoring/Bingo-detection it returns.
-- See .scratch/bingoquest-app/issues/08-completions-api.md for the ticket this implements.

-- ============================================================================
-- List Completions for a Game, and Get My Completions for a Game need no new
-- code: completions_select_team_member (ticket 01) already covers both as
-- plain REST calls - any team member can read every Completion for a shared
-- Game ("Team members can read all Completions ... to see each other's
-- progress"), a non-member gets none ("A user outside the Team cannot read
-- Completions"), and "Get My Completions" is just that same read with an
-- added `?member_id=eq.<self>` filter. "Grouped by member" is a client-side
-- presentation concern over the same flat rows, not a server shape. Same
-- precedent as ticket 05's Create Game / List Tasks / Browse Predefined
-- Task Library needing no new code.
-- ============================================================================

-- ============================================================================
-- board_lines / detect_member_bingo_lines / member_score: plpgsql ports of
-- detectBingos/calculateScore in src/domain/game.ts (ticket 03). Per ADR
-- 0001, Postgres can't call the TS module directly, so the same algorithm is
-- re-implemented position-for-position in SQL - the same "mirror the TS
-- logic in SQL" precedent board_cell_count (ticket 05) and
-- generate_board_layout (ticket 06) already set.
-- ============================================================================

-- Mirrors boardLines() in game.ts exactly: row lines, then column lines,
-- then the main diagonal, then the anti-diagonal, each line an ordered list
-- of {row,col} cells in the same order game.ts builds them in. That order
-- matters: detect_member_bingo_lines and submit_completion below compare two
-- calls' output with plain jsonb `=`, which for a jsonb array is
-- order-sensitive - this only works because the same line is always built
-- in the same position, every call, for a given board size.
--
-- IMMUTABLE: pure function of _board_size, no table access.
create function public.board_lines(_board_size public.board_size)
returns jsonb
language plpgsql
immutable
as $$
declare
  _side int := case _board_size when '3x3' then 3 when '4x4' then 4 when '5x5' then 5 end;
  _lines jsonb := '[]'::jsonb;
  _line jsonb;
  _row int;
  _col int;
begin
  for _row in 0 .. _side - 1 loop
    _line := '[]'::jsonb;
    for _col in 0 .. _side - 1 loop
      _line := _line || jsonb_build_array(jsonb_build_object('row', _row, 'col', _col));
    end loop;
    _lines := _lines || jsonb_build_array(_line);
  end loop;

  for _col in 0 .. _side - 1 loop
    _line := '[]'::jsonb;
    for _row in 0 .. _side - 1 loop
      _line := _line || jsonb_build_array(jsonb_build_object('row', _row, 'col', _col));
    end loop;
    _lines := _lines || jsonb_build_array(_line);
  end loop;

  _line := '[]'::jsonb;
  for _row in 0 .. _side - 1 loop
    _line := _line || jsonb_build_array(jsonb_build_object('row', _row, 'col', _row));
  end loop;
  _lines := _lines || jsonb_build_array(_line);

  _line := '[]'::jsonb;
  for _row in 0 .. _side - 1 loop
    _line := _line || jsonb_build_array(jsonb_build_object('row', _row, 'col', _side - 1 - _row));
  end loop;
  _lines := _lines || jsonb_build_array(_line);

  return _lines;
end;
$$;

-- Mirrors detectBingos() in game.ts: a line counts as a Bingo when every one
-- of its cells is in the Member's completed-positions set. SECURITY INVOKER
-- + STABLE - relies on completions_select_team_member RLS for both this
-- Member's own data and (reused by ticket 10's Leaderboard) any other team
-- Member's, since that policy gates by the caller's own team membership, not
-- by whose completions each row belongs to.
create function public.detect_member_bingo_lines(_game_id uuid, _member_id uuid)
returns jsonb
language plpgsql
security invoker
stable
as $$
declare
  _board_size public.board_size;
  _lines jsonb;
  _completed jsonb;
  _result jsonb := '[]'::jsonb;
  _line jsonb;
  _cell jsonb;
  _is_complete boolean;
begin
  select board_size into _board_size from public.games where id = _game_id;
  if _board_size is null then
    raise exception 'Game not found: %', _game_id;
  end if;

  select coalesce(jsonb_agg(jsonb_build_object('row', t.board_row, 'col', t.board_col)), '[]'::jsonb)
  into _completed
  from public.completions c
  join public.tasks t on t.id = c.task_id
  where c.game_id = _game_id and c.member_id = _member_id;

  _lines := public.board_lines(_board_size);

  for _line in select * from jsonb_array_elements(_lines) loop
    _is_complete := true;

    for _cell in select * from jsonb_array_elements(_line) loop
      if not exists (
        select 1 from jsonb_array_elements(_completed) as comp
        where (comp->>'row')::int = (_cell->>'row')::int
          and (comp->>'col')::int = (_cell->>'col')::int
      ) then
        _is_complete := false;
        exit;
      end if;
    end loop;

    if _is_complete then
      _result := _result || jsonb_build_array(_line);
    end if;
  end loop;

  return _result;
end;
$$;

-- Mirrors calculateScore() in game.ts and CONTEXT.md's Scoring Rules table:
-- +1/Cell, +3/Bingo line, +5 Blackout (every Cell on the Board complete).
-- Deliberately not stored (see the ticket's "Scoring note": "Do not store
-- scores as a column - derive them").
create function public.member_score(_game_id uuid, _member_id uuid)
returns int
language plpgsql
security invoker
stable
as $$
declare
  _board_size public.board_size;
  _completed_count int;
  _bingo_line_count int;
  _cell_count int;
begin
  select board_size into _board_size from public.games where id = _game_id;
  if _board_size is null then
    raise exception 'Game not found: %', _game_id;
  end if;

  select count(*) into _completed_count
  from public.completions
  where game_id = _game_id and member_id = _member_id;

  select jsonb_array_length(public.detect_member_bingo_lines(_game_id, _member_id))
  into _bingo_line_count;

  _cell_count := public.board_cell_count(_board_size);

  return _completed_count * 1
    + _bingo_line_count * 3
    + (case when _completed_count = _cell_count then 5 else 0 end);
end;
$$;

-- ============================================================================
-- Submit Completion
-- ============================================================================

-- SECURITY INVOKER. The explicit Game-not-found/active checks below give a
-- friendlier error than the completions_insert_own RLS tightened further
-- down this migration would on its own (a bare 42501), the same reasoning
-- tickets 05/06 used for their own mutation functions - RLS already
-- authorizes this, the function exists for the clear-error requirement.
-- member_id is always auth.uid(), never a parameter, so "submit on behalf
-- of another Member" has no way in through this function at all (RLS is
-- still the backstop for a direct REST insert).
--
-- Newly-achieved Bingos are computed by calling the stateless
-- detect_member_bingo_lines before and after the insert and diffing the two
-- results, exactly as game.ts's own `detectBingos` doc comment prescribes
-- ("there is no notion of 'newly' vs 'already' detected inside this
-- module" - that diff is this caller's job). The diff's plain jsonb `=`
-- relies on board_lines' per-call-stable ordering, noted above.
create function public.submit_completion(
  _game_id uuid,
  _task_id uuid,
  _completed_at timestamptz default now(),
  _note text default null,
  _photo_url text default null
)
returns jsonb
language plpgsql
security invoker
as $$
declare
  _game public.games;
  _task public.tasks;
  _before_lines jsonb;
  _after_lines jsonb;
  _new_lines jsonb := '[]'::jsonb;
  _line jsonb;
  _completion public.completions;
  _score int;
begin
  begin
    select * into strict _game from public.games where id = _game_id;
  exception when no_data_found then
    raise exception 'Game not found: %', _game_id;
  end;

  if _game.state <> 'active' then
    raise exception 'Cannot submit a Completion for a Game that is not active (current state: %)', _game.state;
  end if;

  begin
    select * into strict _task from public.tasks where id = _task_id;
  exception when no_data_found then
    raise exception 'Task not found: %', _task_id;
  end;

  if _task.game_id <> _game_id then
    raise exception 'Task % does not belong to Game %', _task_id, _game_id;
  end if;

  _before_lines := public.detect_member_bingo_lines(_game_id, auth.uid());

  begin
    insert into public.completions (game_id, task_id, member_id, completed_at, note, photo_url)
    values (_game_id, _task_id, auth.uid(), coalesce(_completed_at, now()), _note, _photo_url)
    returning * into _completion;
  exception when unique_violation then
    raise exception 'You have already completed this Task';
  end;

  _after_lines := public.detect_member_bingo_lines(_game_id, auth.uid());

  for _line in select * from jsonb_array_elements(_after_lines) loop
    if not exists (
      select 1 from jsonb_array_elements(_before_lines) as b where b = _line
    ) then
      _new_lines := _new_lines || jsonb_build_array(_line);
    end if;
  end loop;

  _score := public.member_score(_game_id, auth.uid());

  return jsonb_build_object(
    'completion', jsonb_build_object(
      'id', _completion.id,
      'game_id', _completion.game_id,
      'task_id', _completion.task_id,
      'member_id', _completion.member_id,
      'completed_at', _completion.completed_at,
      'note', _completion.note,
      'photo_url', _completion.photo_url
    ),
    'score', _score,
    'new_bingo_lines', _new_lines
  );
end;
$$;

-- ============================================================================
-- Close a pre-existing gap in completions_insert_own (ticket 01), found
-- while implementing this ticket: it checked `member_id = auth.uid()` and
-- (ticket 07) that the Game is active, but never that the caller is
-- actually a member of the Game's Team. submit_completion above is safe
-- regardless (a non-member's initial Game lookup is hidden by
-- games_select_team_member RLS, so it never reaches the insert), but a
-- direct REST insert bypassing the function was not - an outsider could
-- attach a Completion row to any active Game they can guess the id of,
-- corrupting exactly the data this ticket's "Team members can read all
-- Completions ... to see each other's progress" and ticket 10's Leaderboard
-- depend on being genuinely team-scoped. Dropped and recreated (not
-- ALTER POLICY'd), matching this app's established convention for RLS
-- tightenings.
-- ============================================================================

drop policy completions_insert_own on public.completions;

create policy completions_insert_own on public.completions
  for insert to authenticated with check (
    member_id = auth.uid()
    and exists (
      select 1 from public.games g
      where g.id = completions.game_id
        and g.state = 'active'
        and public.is_team_member(g.team_id, auth.uid())
    )
  );
