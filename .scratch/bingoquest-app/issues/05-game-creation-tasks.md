# 05: Game creation + Task management (Draft state)

**What to build:** A Leader can create a Game in Draft state, add and remove Tasks, browse the predefined Task library, and see a live count of how many slots remain. The Game cannot be launched until all slots are filled. No board positions are assigned yet — that happens in ticket 06.

**Blocked by:** 04

**Status:** ready-for-agent (fully implemented and verified; kept at this label only because the tracker has no "complete" label — same gap noted in tickets 03/04)

## Operations

### Create Game (Draft)
- Insert a `games` row with state `draft`, board size, name, start date, end date, and board visibility toggle
- Must be called by the Team's Leader (enforce via RLS or server check)

### Add Task
- Insert a `tasks` row (text only; `row` and `col` are null in Draft)
- Validate that the number of tasks does not exceed the board's slot count (9 / 16 / 25)

### Delete Task
- Delete a `tasks` row by id
- Only allowed while Game is in `draft` state

### Edit Task text
- Update the `text` of a `tasks` row
- Only allowed while Game is in `draft` state

### List Tasks for a Game
- Return all Tasks for the Game (with positions if already assigned)

### Browse Predefined Task Library
- Return all `predefined_tasks` rows, optionally filtered by category
- Read-only; no auth constraint beyond being signed in

### Game readiness check
- Derived from task count vs board size — no separate endpoint needed; include a `slots_remaining` field in the Game response

## Acceptance criteria

- [x] A Leader can create a Game in `draft` state
- [x] A non-Leader Team member cannot create a Game (returns 403)
- [x] Adding more tasks than the board size allows returns a clear error
- [x] Deleting a task from a non-draft game returns a clear error
- [x] `slots_remaining` is accurate after each add/delete
- [x] Predefined task library returns results filtered by category
- [x] A Game with 0 `slots_remaining` is marked as launch-ready in the response

## Comments

- **Create Game, List Tasks for a Game, and Browse Predefined Task Library needed no new code at all.** Ticket 01's existing RLS already covers all three as plain REST calls: `games_insert_leader` for creation, `tasks_select_team_member` for listing, and `predefined_tasks_select_all` for the library — category filtering is just an ordinary REST query param (`?category=eq.sport`) against an already-seeded table, nothing to implement. This follows [ADR 0001](../../../docs/adr/0001-teams-operations-as-postgres-rpc.md)'s logic one step further: where ticket 04 needed RPC because of generated-value/retry logic, these three need nothing beyond RLS because there's no logic beyond "can this user see/write this row."
- Implemented the rest as `apps/api/supabase/migrations/20261130151155_add_game_task_operations.sql`: `board_cell_count(board_size)`, `get_game_by_id`, `add_task`, `delete_task`, `update_task_text` (named `get_game_by_id`, not `get_game`, to match ticket 04's `get_team_by_id` naming convention). All `SECURITY INVOKER` — unlike ticket 04, nothing here needs to look up a row before the caller has a qualifying relationship to it, so there's no RLS/`RETURNING` ordering trap of that kind to work around (a different RLS interaction did bite, see below).
- `get_game_by_id` returns the Game plus its Tasks and two derived fields (`slots_remaining`, `launch_ready`); the three Task mutations return this same shape, so the client never needs a second round-trip after a mutation. `launch_ready` is deliberately not the `games.state` enum's `ready` value — `CONTEXT.md` defines Ready as "All Tasks added, board generated," which bundles in ticket 06's board generation; this field is narrower (only "every Task slot is filled"). **Glossary gap, flagged rather than silently extended**: neither `launch` nor `launch_ready` appears in `CONTEXT.md`'s glossary table, even though "launch" is already used elsewhere (`spec.md`'s Game State Machine, this repo's own README) — worth closing via `/domain-modeling`, not resolved here.
- **The ticket's "Add Task" operation doesn't repeat the "Only allowed while Game is in draft state" line that Delete/Edit Task both have — applied it to Add Task anyway.** Board positions are assigned once, at launch (ticket 06), from the Task count at that moment; allowing an add afterward would silently desync the Board from the Game Domain Logic module (ticket 03), which treats `taskCount` as fixed per Game. Confirmed as the right call by the spec review: `spec.md`'s Board Generation section and ticket 03's domain logic both treat `taskCount` as fixed once positions are assigned.
- **Explicit Leader + draft-state checks inside the RPCs — corrected after review to state precisely what each one actually adds**, rather than the first draft's overclaim that RLS "already enforces both." It doesn't: `tasks_insert_leader`/`update_leader`/`delete_leader` enforce leadership only — RLS has no concept of Game state anywhere in this schema. So the Leader check is genuinely redundant with RLS (kept for a friendlier message than INSERT's opaque `42501`, and because UPDATE/DELETE's RLS mismatch doesn't raise at all — it just matches zero rows and "succeeds" silently, which is the real motivation here); the draft-state check has no RLS backup at all and is these functions' *only* enforcement of that rule.
- **A real concurrency gap was caught by the spec review, and fixing it surfaced a second bug of its own**: two concurrent `add_task` calls for the same Game could both pass the slot-count check before either commits, overshooting the board's Cell count with nothing to catch it (unlike ticket 04's invite-code collision, no unique constraint backstops this). Fixed with `select ... for update` to lock the Game row — but combining that lock with the function's initial lookup broke the error message for a non-Leader: Postgres's `SELECT ... FOR UPDATE` also requires the table's *UPDATE* RLS policy to pass, not just SELECT, so a non-Leader's lookup failed `games_update_leader` and surfaced a misleading "Game not found" instead of "Only the Team Leader can add Tasks." Fixed by taking the lock as a separate statement, only after the Leader check has already passed (at which point `games_update_leader`'s condition is known to hold, so the lock always succeeds for a legitimate caller). `delete_task`/`update_task_text` don't need this lock at all — they operate on one already-identified row with no count-based invariant — so they were left on a plain `select`, not given a matching (and unnecessary) lock.
- **Verification method**: same as tickets 01/02/04 — no Vitest suite (the behavior under test is RLS + state-machine logic, not a pure function), verified against a local Supabase instance with real signed-up users (a Leader and a joined Member) calling the RPCs over HTTP. Specifically verified: Leader creates a Game in `draft`; a Leader's direct REST insert with `state: 'active'` is rejected by the tightened `games_insert_leader` policy (see below); Member's attempt to create a Game gets a `42501` → 403; `get_game_by_id` right after creation shows `slots_remaining: 9, launch_ready: false` for a 3×3 board; adding 9 Tasks walks `slots_remaining` down to 0 one at a time; a 10th add gets a `P0001` → 400 with a clear message, not a 500; `get_game_by_id` then shows `launch_ready: true`; a non-Leader's `add_task` gets "Only the Team Leader can add Tasks" (not the misleading "Game not found" the first version of the lock produced); plain REST `GET /tasks?game_id=eq...` lists all 9; deleting one Task brings `slots_remaining` back to 1; editing a Task's text persists; a non-Leader's `delete_task`/`update_task_text` get a clear error, not a silent no-op; manually flipping the Game to `active` makes all three mutations fail with a clear "not in draft" message; the predefined library's category filter returns only matching rows. **Also fired two genuinely concurrent `add_task` calls** (backgrounded shell processes, not sequential) at the last open slot on a 3×3 board: exactly one succeeded, the other got the slot-count error, and the final Task count was exactly 9, never 10 — confirming the row lock actually closes the race rather than just looking like it should.
- **A real bug in the schema's own RLS was caught by the spec review**: `games_insert_leader` (ticket 01) checked leadership but never constrained `state` — a Leader's direct REST insert could set `state` to anything; `'draft'` only held because of the column default, not because anything enforced it, so "a Leader can create a Game in draft state" was incidental, not guaranteed. Tightened in this migration to `with check (is_team_leader(team_id, auth.uid()) and state = 'draft')`.
- Not implemented: board position assignment and the launch transition itself (draft → ready) — ticket 06's scope, explicitly excluded here ("No board positions are assigned yet").
