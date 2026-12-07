# 16: Game creation + Task management (Leader)

**What to build:** A Leader can create a Game in Draft state, add/edit/delete Tasks, browse the predefined Task library, and see a live count of remaining slots. No board positions yet — that's ticket 17.

**Blocked by:** 14; backend 05

**Status:** ready-for-agent

## Screens / Flow

- **New Game form**: name, board size picker (3×3 / 4×4 / 5×5), start date, end date, board-visibility toggle → inserts a `games` row (per backend ticket 05 this is a plain insert under `games_insert_leader` RLS, not an RPC — state defaults to `draft`)
- **Task list screen**: add a Task (free text) via `add_task`; edit a Task's text via `update_task_text`; delete a Task via `delete_task`
- **Predefined Task library**: browse/filter by category (`?category=eq.<x>` against `predefined_tasks`), "add to board" from a library entry calls `add_task` the same as a custom Task
- **Live slot counter**: `get_game_by_id`'s `slots_remaining` / `launch_ready` fields drive a "X of Y slots filled" indicator; the "Continue to Launch" action (→ ticket 17) is disabled until `launch_ready` is true
- Only the Team's Leader should ever see an entry point into this flow — don't rely on the backend's 403 alone to hide it

## Acceptance criteria

- [ ] A Leader can create a Game with all required fields; it appears in `draft` state
- [ ] A non-Leader Team member has no UI path to create a Game for that Team
- [ ] Adding a Task updates the slot counter immediately; adding past the board size's limit surfaces the backend's error clearly, not a crash
- [ ] Editing and deleting Tasks works and is reflected immediately in the list
- [ ] The predefined Task library can be filtered by category and a selected entry is added as a Task
- [ ] "Continue to Launch" is disabled until `launch_ready` is true, with a visible reason why (e.g. "3 of 9 slots filled")
