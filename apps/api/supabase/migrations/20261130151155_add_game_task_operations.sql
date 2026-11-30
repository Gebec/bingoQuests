-- Game creation + Task management (Draft state).
-- See .scratch/bingoquest-app/issues/05-game-creation-tasks.md for the ticket this implements.

-- ============================================================================
-- Create Game, List Tasks for a Game, and Browse Predefined Task Library need
-- no new code: ticket 01's existing RLS already covers them as plain REST
-- calls - games_insert_leader (leader-only insert), tasks_select_team_member
-- (member-only read), and predefined_tasks_select_all (any signed-in user,
-- with category filtering being an ordinary REST query param).
--
-- The Task mutations below DO need new functions, per ADR 0001 - but for a
-- different reason than that ADR's own examples (a generated-value retry
-- loop, an RLS/RETURNING ordering trap): existing RLS already fully
-- authorizes every one of these operations, so the gap isn't missing
-- authorization, it's a missing CLEAR failure. An RLS-rejected INSERT raises
-- an opaque 42501; an RLS-hidden UPDATE/DELETE raises nothing at all and
-- silently matches zero rows. Both fail the ticket's explicit "clear error"
-- acceptance criteria, which is the actual justification for the functions
-- below - an extension of ADR 0001's rationale, not a direct instance of it.
-- ============================================================================

-- ============================================================================
-- games_insert_leader (ticket 01) checks leadership but never constrained
-- `state`, so a Leader's direct REST insert could set state to anything -
-- 'draft' only happened to hold because of the column default, not because
-- anything enforced it. Tightened here so "a Leader can create a Game in
-- draft state" (this ticket's first acceptance criterion) is actually
-- guaranteed, not incidental; all state transitions belong to tickets 06/07,
-- never to the initial insert.
-- ============================================================================

drop policy games_insert_leader on public.games;

create policy games_insert_leader on public.games
  for insert to authenticated
  with check (public.is_team_leader(team_id, auth.uid()) and state = 'draft');

-- Exposed as an RPC endpoint like every function here (PostgREST exposes the
-- whole schema; nothing below restricts EXECUTE, matching ticket 04's
-- generate_invite_code precedent) - not actually private, just not meant to
-- be called directly by a client.
create function public.board_cell_count(_board_size public.board_size)
returns int
language sql
immutable
as $$
  select case _board_size
    when '3x3' then 9
    when '4x4' then 16
    when '5x5' then 25
  end;
$$;

-- ============================================================================
-- Get Game by ID (+ its Tasks, + derived slots_remaining/launch_ready)
-- ============================================================================

-- SECURITY INVOKER: the caller can already see this Game and its Tasks under
-- existing RLS (games_select_team_member, tasks_select_team_member) - unlike
-- ticket 04, nothing here needs to look up a row before the caller has a
-- qualifying relationship to it, so there's no RLS/RETURNING ordering trap.
--
-- `launch_ready` is deliberately not the games.state enum's 'ready' value:
-- CONTEXT.md defines Ready as "All Tasks added, board generated", which
-- bundles in ticket 06's board generation. This field is narrower - only "the
-- Leader has filled every Task slot" - true before the Game is actually
-- Ready. "Launch"/"launch_ready" aren't in CONTEXT.md's glossary table today,
-- though "launch" already appears in spec.md's Game State Machine and this
-- repo's README; noted as a glossary gap worth closing, not silently invented
-- here.
create function public.get_game_by_id(_game_id uuid)
returns jsonb
language plpgsql
security invoker
stable
as $$
declare
  _result jsonb;
begin
  select jsonb_build_object(
    'id', g.id,
    'team_id', g.team_id,
    'name', g.name,
    'board_size', g.board_size,
    'start_date', g.start_date,
    'end_date', g.end_date,
    'board_visible_before_start', g.board_visible_before_start,
    'state', g.state,
    'tasks', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', t.id,
          'text', t.text,
          'board_row', t.board_row,
          'board_col', t.board_col
        )
        order by t.id
      )
      from public.tasks t
      where t.game_id = g.id
    ), '[]'::jsonb),
    'slots_remaining',
      public.board_cell_count(g.board_size)
        - (select count(*) from public.tasks where game_id = g.id),
    'launch_ready',
      public.board_cell_count(g.board_size)
        - (select count(*) from public.tasks where game_id = g.id) = 0
  )
  into _result
  from public.games g
  where g.id = _game_id;

  if _result is null then
    raise exception 'Game not found: %', _game_id;
  end if;

  return _result;
end;
$$;

-- ============================================================================
-- Add Task
-- ============================================================================

-- SECURITY INVOKER. The Leader check below is redundant with
-- tasks_insert_leader's RLS (which does raise a real error on its own, just
-- an opaque one) - kept for a friendlier message. The draft-state and
-- slot-count checks have no RLS backup at all; RLS has no concept of either,
-- so this function is their only enforcement. Draft-only is applied here even
-- though the ticket's own "Add Task" operation doesn't repeat the "Only
-- allowed while Game is in draft state" line that Delete/Edit Task both have:
-- board positions are assigned once, at launch (ticket 06), from the Task
-- count at that moment, so allowing an add afterward would silently desync
-- the Board from the Game Domain Logic module (ticket 03), which treats
-- taskCount as fixed per Game.
--
-- The lock below is a separate statement from the lookup above, deliberately:
-- `SELECT ... FOR UPDATE` doesn't only apply the table's SELECT RLS policy,
-- it also requires the UPDATE policy (games_update_leader) to pass for the
-- row to come back at all. Combining the lock with the initial lookup meant
-- a non-Leader's call failed games_update_leader's check before reaching the
-- explicit "Only the Team Leader..." error below, surfacing a misleading
-- "Game not found" instead. Taking the lock only after the Leader check has
-- already passed avoids that - by then games_update_leader's condition
-- (leader_id = auth.uid()) is known to hold for this row, so the lock always
-- succeeds for a legitimate caller. It still serializes two concurrent
-- add_task calls for the same Game, so they can't both pass the slot-count
-- check below before either commits (which would overshoot the board's Cell
-- count with no constraint to catch it, unlike ticket 04's invite-code
-- collision).
create function public.add_task(_game_id uuid, _text text)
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
    raise exception 'Only the Team Leader can add Tasks';
  end if;

  if _game.state <> 'draft' then
    raise exception 'Cannot add a Task to a Game that is not in draft (current state: %)', _game.state;
  end if;

  perform 1 from public.games where id = _game_id for update;

  select count(*) into _task_count from public.tasks where game_id = _game_id;
  _cell_count := public.board_cell_count(_game.board_size);

  if _task_count >= _cell_count then
    raise exception 'Game already has the maximum of % Tasks for a % Board', _cell_count, _game.board_size;
  end if;

  insert into public.tasks (game_id, text) values (_game_id, _text);

  return public.get_game_by_id(_game_id);
end;
$$;

-- ============================================================================
-- Delete Task
-- ============================================================================

-- SECURITY INVOKER. The explicit Leader check below duplicates what
-- tasks_delete_leader's RLS already enforces for the DELETE itself, but that
-- policy failing doesn't raise an error - it just makes the row invisible to
-- the statement, so a non-Leader's DELETE would match zero rows and "succeed"
-- silently. The draft-state check has no RLS backup at all (RLS has no
-- concept of Game state); this function is its only enforcement. Without
-- either check, a disallowed call would get back a 200 having deleted
-- nothing: not a security hole, but a confusing silent no-op that fails the
-- ticket's "clear error" requirement.
create function public.delete_task(_task_id uuid)
returns jsonb
language plpgsql
security invoker
as $$
declare
  _task public.tasks;
  _game public.games;
begin
  begin
    select * into strict _task from public.tasks where id = _task_id;
  exception when no_data_found then
    raise exception 'Task not found: %', _task_id;
  end;

  select * into _game from public.games where id = _task.game_id;

  if not public.is_team_leader(_game.team_id, auth.uid()) then
    raise exception 'Only the Team Leader can delete Tasks';
  end if;

  if _game.state <> 'draft' then
    raise exception 'Cannot delete a Task from a Game that is not in draft (current state: %)', _game.state;
  end if;

  delete from public.tasks where id = _task_id;

  return public.get_game_by_id(_game.id);
end;
$$;

-- ============================================================================
-- Edit Task text
-- ============================================================================

-- SECURITY INVOKER, same reasoning as delete_task above: the Leader check
-- duplicates tasks_update_leader's RLS (a disallowed UPDATE matches zero rows
-- rather than erroring); the draft-state check has no RLS backup at all and
-- is this function's only enforcement of that rule.
create function public.update_task_text(_task_id uuid, _text text)
returns jsonb
language plpgsql
security invoker
as $$
declare
  _task public.tasks;
  _game public.games;
begin
  begin
    select * into strict _task from public.tasks where id = _task_id;
  exception when no_data_found then
    raise exception 'Task not found: %', _task_id;
  end;

  select * into _game from public.games where id = _task.game_id;

  if not public.is_team_leader(_game.team_id, auth.uid()) then
    raise exception 'Only the Team Leader can edit Tasks';
  end if;

  if _game.state <> 'draft' then
    raise exception 'Cannot edit a Task on a Game that is not in draft (current state: %)', _game.state;
  end if;

  update public.tasks set text = _text where id = _task_id;

  return public.get_game_by_id(_game.id);
end;
$$;
