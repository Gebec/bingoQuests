# 05: Game creation + Task management (Draft state)

**What to build:** A Leader can create a Game in Draft state, add and remove Tasks, browse the predefined Task library, and see a live count of how many slots remain. The Game cannot be launched until all slots are filled. No board positions are assigned yet — that happens in ticket 06.

**Blocked by:** 04

**Status:** ready-for-agent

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

- [ ] A Leader can create a Game in `draft` state
- [ ] A non-Leader Team member cannot create a Game (returns 403)
- [ ] Adding more tasks than the board size allows returns a clear error
- [ ] Deleting a task from a non-draft game returns a clear error
- [ ] `slots_remaining` is accurate after each add/delete
- [ ] Predefined task library returns results filtered by category
- [ ] A Game with 0 `slots_remaining` is marked as launch-ready in the response
