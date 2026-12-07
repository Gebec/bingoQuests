# 20: Leaderboard screen

**What to build:** The ranked Leaderboard for a Game, with a podium, per-Member Bingo progress, own-row highlight, and a This Game / All Time toggle.

**Blocked by:** 18; backend 10

**Status:** ready-for-agent

## Screen

- **This Game**: ranked list from the Game Leaderboard operation — rank, avatar/name, Points, a per-Member Bingo-progress bar (their `bingoCount` against the board's maximum possible lines for its size)
- Top-3 podium treatment rendered above the ranked list
- The signed-in user's row is visually highlighted regardless of rank
- **All Time toggle**: switches to the All-Time Leaderboard operation, scoped to the Team, summed across all of its Games (including ended ones)
- Reachable both as its own screen/tab and as a shortcut from the Board screen's header (ticket 18)

## Acceptance criteria

- [ ] The ranked list matches the Game Leaderboard API's order exactly, including its tie-break rule
- [ ] A Member with zero Completions appears at the bottom of the list, not omitted
- [ ] The current user's row is visually highlighted regardless of their rank
- [ ] The top 3 Members render in the podium treatment
- [ ] Toggling "All Time" shows Team-wide totals across all Games, not just the current one
- [ ] The Leaderboard is reachable from the Board screen without a full navigation reset
