# 15: Home screen + Profile screen

**What to build:** The Home screen's active-Games carousel and the Profile screen.

**Blocked by:** 14; backend 10 (Leaderboard API, for each card's rank/Points)

**Status:** ready-for-agent

## Home screen

- Active-Games carousel: one card per Game, across all of the user's Teams, currently in `active` state
- Each card shows: Game name, Team name, current rank, current Points, days remaining
  - Rank and Points come from backend ticket 10's Game Leaderboard operation, filtered to the signed-in user — **this card content is blocked on that backend ticket landing**; days remaining is computed client-side from the Game's end date
- Tapping a card opens that Game's Board (ticket 18)
- Empty state when the user has no active Games across any Team

## Profile screen

- Shows display name, avatar, and email (from `profiles` + the authenticated user)
- Sign-out action: clears the Supabase session; ticket 12's route guard returns the user to the auth stack

## Acceptance criteria

- [ ] The carousel shows exactly the Games that are `active` across all of the user's Teams — none from `draft`, `ready`, or `ended` Games
- [ ] Each card's rank and Points match the Game Leaderboard API's output for that Game and user
- [ ] Days remaining is computed from the Game's end date and is correct at any point during the Game, not cached stale for the session
- [ ] A user with zero active Games sees an empty state, not a blank screen or a crash
- [ ] Profile screen shows the signed-in user's correct display name and email
- [ ] Signing out returns the user to the auth stack and clears the persisted session (relaunching does not restore it)
