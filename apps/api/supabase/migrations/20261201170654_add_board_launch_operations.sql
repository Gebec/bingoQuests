-- Board generation + Game launch (Draft -> Ready), and Board visibility on read.
-- See .scratch/bingoquest-app/issues/06-board-generation-launch.md for the ticket this implements.

-- ============================================================================
-- generate_board_layout: plpgsql port of src/domain/game.ts's generateBoardLayout.
--
-- Per ADR 0001, server-side operations are Postgres functions, not calls out
-- to the TypeScript domain module (Postgres can't invoke Node code) - so the
-- same Fisher-Yates-from-the-end algorithm is re-implemented here in SQL,
-- mirroring the TS version position-for-position: build the full row-major
-- grid, shuffle it, take the first _task_count cells. board_cell_count
-- (ticket 05) already established this same "mirror the TS logic in SQL"
-- precedent for the board_size -> cell-count mapping.
--
-- VOLATILE (default) rather than stable/immutable, since it calls random().
-- Exposed as an RPC like board_cell_count, but meant to be called from the
-- functions below, not directly by clients.
-- ============================================================================

create function public.generate_board_layout(_task_count int, _board_size public.board_size)
returns table (position_index int, board_row int, board_col int)
language plpgsql
as $$
declare
  _side int := case _board_size when '3x3' then 3 when '4x4' then 4 when '5x5' then 5 end;
  _cell_count int := _side * _side;
  _positions int[];
  _i int;
  _j int;
  _tmp int;
begin
  if _task_count > _cell_count then
    raise exception 'Cannot place % Tasks on a % Board (% Cells)', _task_count, _board_size, _cell_count;
  end if;

  -- Row-major flat index: flat = row * side + col, so row = flat / side, col = flat % side.
  _positions := array(select generate_series(0, _cell_count - 1));

  for _i in reverse (_cell_count - 1) .. 1 loop
    _j := floor(random() * (_i + 1))::int;
    _tmp := _positions[_i + 1];
    _positions[_i + 1] := _positions[_j + 1];
    _positions[_j + 1] := _tmp;
  end loop;

  for _i in 0 .. _task_count - 1 loop
    position_index := _i;
    board_row := _positions[_i + 1] / _side;
    board_col := _positions[_i + 1] % _side;
    return next;
  end loop;
end;
$$;

-- ============================================================================
-- Shuffle Board (preview)
-- ============================================================================

-- SECURITY INVOKER: the initial lookup relies on games_select_team_member RLS,
-- same as add_task/delete_task/update_task_text (ticket 05) - a non-member's
-- call fails at "Game not found" rather than reaching the Leader check below,
-- the same deliberate non-distinction get_team_by_id documents (ticket 04).
--
-- Stateless and non-persisting by construction: this only reads games/tasks
-- and calls the set-returning generate_board_layout above, never writes.
-- Tasks are ordered by id (matching get_game_by_id's own task ordering) and
-- zipped with the generated layout by position_index, so repeated calls can
-- return different (and differently-ordered) layouts for the same Tasks.
--
-- The ticket doesn't list a draft-state requirement for this operation the
-- way it does for Launch, but its own description - "Called by the Leader
-- before confirming launch" - only makes sense pre-launch (board positions
-- are fixed forever once launch_game runs), so draft-only is enforced here
-- too, for a clear error rather than a confusing no-op preview of a Board
-- that can never be shuffled for real again. Same precedent as add_task
-- (ticket 05) adding a draft-only check beyond its ticket's literal text.
--
-- Return shape mirrors get_board's envelope (game_id/board_size/tasks),
-- rather than a bare array, to match the rest of this migration's house
-- style (get_team_by_id/get_game_by_id/get_board all return an object).
create function public.shuffle_board_preview(_game_id uuid)
returns jsonb
language plpgsql
security invoker
as $$
declare
  _game public.games;
  _task_count int;
  _tasks jsonb;
begin
  begin
    select * into strict _game from public.games where id = _game_id;
  exception when no_data_found then
    raise exception 'Game not found: %', _game_id;
  end;

  if not public.is_team_leader(_game.team_id, auth.uid()) then
    raise exception 'Only the Team Leader can preview a Board shuffle';
  end if;

  if _game.state <> 'draft' then
    raise exception 'Cannot preview a Board shuffle for a Game that is not in draft (current state: %)', _game.state;
  end if;

  select count(*) into _task_count from public.tasks where game_id = _game_id;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', ot.id,
      'text', ot.text,
      'board_row', l.board_row,
      'board_col', l.board_col
    )
    order by l.board_row, l.board_col
  ), '[]'::jsonb)
  into _tasks
  from (
    select id, text, row_number() over (order by id) - 1 as idx
    from public.tasks
    where game_id = _game_id
  ) ot
  join public.generate_board_layout(_task_count, _game.board_size) l
    on l.position_index = ot.idx;

  return jsonb_build_object(
    'game_id', _game.id,
    'board_size', _game.board_size,
    'tasks', _tasks
  );
end;
$$;

-- ============================================================================
-- Launch Game (confirm)
-- ============================================================================

-- SECURITY INVOKER, same two-step lock pattern as add_task (ticket 05): the
-- Leader check runs first against an unlocked read, then the row is locked -
-- by then games_update_leader's condition is known to hold, so the lock
-- always succeeds for a legitimate caller instead of a non-Leader's call
-- failing confusingly on the UPDATE policy before reaching the Leader check.
--
-- Unlike add_task, the game row is re-selected (not just locked) after the
-- Leader check, and `state` is re-checked against that fresh read - closing a
-- race where a concurrent launch_game call for the same Game committed
-- between the first (unlocked) read and this lock being granted.
--
-- The position assignment is a single `update ... from` statement touching
-- every Task row for this Game at once, so it's atomic by construction: it
-- either assigns every position or (on any error, e.g. a unique_violation on
-- tasks_game_board_position_key, which can't actually happen here since
-- generate_board_layout only ever emits distinct positions) assigns none,
-- per the ticket's "partial position assignment cannot occur" criterion.
create function public.launch_game(_game_id uuid)
returns jsonb
language plpgsql
security invoker
as $$
declare
  _game public.games;
  _task_count int;
  _cell_count int;
begin
  begin
    select * into strict _game from public.games where id = _game_id;
  exception when no_data_found then
    raise exception 'Game not found: %', _game_id;
  end;

  if not public.is_team_leader(_game.team_id, auth.uid()) then
    raise exception 'Only the Team Leader can launch a Game';
  end if;

  select * into _game from public.games where id = _game_id for update;

  if _game.state <> 'draft' then
    raise exception 'Cannot launch a Game that is not in draft (current state: %)', _game.state;
  end if;

  select count(*) into _task_count from public.tasks where game_id = _game_id;
  _cell_count := public.board_cell_count(_game.board_size);

  if _task_count <> _cell_count then
    raise exception 'Cannot launch: % of % Task slots filled for a % Board', _task_count, _cell_count, _game.board_size;
  end if;

  with ordered_tasks as (
    select id, row_number() over (order by id) - 1 as idx
    from public.tasks
    where game_id = _game_id
  ), layout as (
    select * from public.generate_board_layout(_task_count, _game.board_size)
  )
  update public.tasks t
  set board_row = l.board_row, board_col = l.board_col
  from ordered_tasks ot
  join layout l on l.position_index = ot.idx
  where t.id = ot.id;

  update public.games set state = 'ready' where id = _game_id;

  return public.get_board(_game_id);
end;
$$;

-- ============================================================================
-- Read Board, and the visibility rule that gates it
-- ============================================================================

-- Tightens tasks_select_team_member (ticket 01) so a non-Leader Member can no
-- longer read board_row/board_col (or even which Tasks exist) via a plain
-- REST call to `tasks` once the Game is ready with the Board hidden - RLS has
-- no way to turn this into an error, only into zero rows, so get_board below
-- adds the explicit, clearly-failing check this ticket's "return 403"
-- criterion actually requires. This policy is the defense-in-depth half of
-- that: it closes the same gap for any direct REST read of `tasks`, not just
-- calls through get_board. Draft/active/ended games are unaffected (state <>
-- 'ready' short-circuits true), matching "If Game is in active or ended
-- state, always return the Board to all Members".
drop policy tasks_select_team_member on public.tasks;

create policy tasks_select_team_member on public.tasks
  for select to authenticated using (
    exists (
      select 1 from public.games g
      where g.id = tasks.game_id
        and public.is_team_member(g.team_id, auth.uid())
        and (
          g.state <> 'ready'
          or g.board_visible_before_start
          or public.is_team_leader(g.team_id, auth.uid())
        )
    )
  );

-- SECURITY INVOKER + stable: the initial lookup relies on games_select_team_member
-- RLS (member-only), same non-distinguishing "Game not found" for a non-member
-- as get_team_by_id (ticket 04). The explicit visibility check below exists
-- because the RLS tightening above can only make a disallowed read return
-- zero rows, never an error - raising with SQLSTATE 'PT403' is PostgREST's
-- documented convention for sending a specific HTTP status (403 here) rather
-- than its default 400 for a plain `raise exception`.
create function public.get_board(_game_id uuid)
returns jsonb
language plpgsql
security invoker
stable
as $$
declare
  _game public.games;
  _tasks jsonb;
begin
  begin
    select * into strict _game from public.games where id = _game_id;
  exception when no_data_found then
    raise exception 'Game not found: %', _game_id;
  end;

  if _game.state = 'ready'
     and not _game.board_visible_before_start
     and not public.is_team_leader(_game.team_id, auth.uid())
  then
    raise sqlstate 'PT403' using message = 'The Board is not visible before the Game starts';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', t.id,
      'text', t.text,
      'board_row', t.board_row,
      'board_col', t.board_col
    )
    order by t.board_row, t.board_col
  ), '[]'::jsonb)
  into _tasks
  from public.tasks t
  where t.game_id = _game_id;

  return jsonb_build_object(
    'game_id', _game.id,
    'board_size', _game.board_size,
    'state', _game.state,
    'tasks', _tasks
  );
end;
$$;
