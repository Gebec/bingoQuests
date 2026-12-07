# 21: Game end + winner screen

**What to build:** When a Game ends, Members see a winner announcement and the final Leaderboard instead of the live Board; the Leader gets a "start a new Game" path.

**Blocked by:** 20; backend 07

**Status:** ready-for-agent

## Flow

- When a Game's state is `ended` (confirmed via ticket 12's client-side `getGameState` fallback against the server's `games.state`), opening it shows a Winner Announcement screen instead of the live Board
- Winner Announcement: the #1-ranked Member from the Game Leaderboard (ticket 20), with a celebratory treatment
- Final Leaderboard: the same Game Leaderboard view (ticket 20), framed as final/read-only
- From an ended Game, the Team's Leader sees a "Start a new Game" action that opens ticket 16's New Game form, scoped to the same Team

## Acceptance criteria

- [ ] An ended Game shows the winner announcement the first time any Member opens it after it ends
- [ ] The winner shown matches the #1 rank on the final Leaderboard
- [ ] The final Leaderboard is reachable and shows the same ranked data a live Leaderboard would have shown at the moment the Game ended
- [ ] A tie for #1 is handled without crashing, using ticket 20's tie-break rule consistently
- [ ] "Start a new Game" is visible only to the Team's Leader and creates a new `draft` Game for the same Team
