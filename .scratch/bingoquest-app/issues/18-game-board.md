# 18: Game Board screen (Member)

**What to build:** The Board view for an active (or pre-start / ended) Game: grid of Cells, completion state, Bingo-line highlighting, and a header with the Member's progress.

**Blocked by:** 17; backend 10 (Leaderboard API, for the header's rank figure)

**Status:** ready-for-agent

## Screen

- Grid sized to the Game's board size (3×3 / 4×4 / 5×5), one Cell per Task, via `get_board`
- Cell states: incomplete (dark), completed (amber); Cells belonging to a completed Bingo line get a distinct highlighted treatment (and, per ticket 19, a "+3"/"+5" badge at the moment that line is scored)
- Header: current rank (from backend ticket 10's Game Leaderboard, filtered to self — **blocked on that ticket**), Points, days remaining, completed-Cell count, Bingo count
- **Pre-start, visible board** (`ready` + `board_visible_before_start = true`): render the same grid read-only — no tap action, no header progress stats (nothing has started)
- **Pre-start, hidden board** (`ready` + `board_visible_before_start = false`): show a "Board not revealed yet" placeholder instead of calling `get_board`, which backend ticket 06 confirms will 403 for a non-Leader in this state
- **Ended Game**: Board still renders, read-only, showing final state
- Tapping an incomplete Cell opens the Completion sheet (ticket 19); tapping a completed Cell opens its Completion details (also ticket 19)
- On load, apply ticket 12's client-side `getGameState` fallback check before deciding which of the above modes to render

## Acceptance criteria

- [ ] The grid renders the correct number of Cells for the Game's board size, each showing its Task's text
- [ ] Completed vs. incomplete Cells are visually distinct
- [ ] Completed Bingo lines stay visually highlighted after navigating away and back
- [ ] Header stats match what the Leaderboard API and the Game's own dates report
- [ ] A `ready`, visible-board Game renders the grid read-only with no tap action and no progress header
- [ ] A `ready`, hidden-board Game shows the placeholder — never an error or a 403 surfaced to the user
- [ ] An `ended` Game's Board renders read-only with its final state
