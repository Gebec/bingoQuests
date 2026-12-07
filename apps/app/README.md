# BingoQuests — App

Frontend for BingoQuests, a React Native app built with [Expo](https://expo.dev), targeting iOS ands Android from a single codebase.

See the root [`CONTEXT.md`](../../CONTEXT.md) for domain vocabulary and [`.scratch/bingoquest-app/spec.md`](../../.scratch/bingoquest-app/spec.md) for the full spec and user stories. The [Lovable prototype](https://id-preview--2dbdaef1-cd12-4f25-84be-b30b03a68711.lovable.app/) is the visual reference for every screen (use "Sign in with Email" to bypass auth). Implementation tickets for this app are tracked in [`.scratch/bingoquest-app/issues/`](../../.scratch/bingoquest-app/issues/) (tickets 12+ — tickets 01–11 are the backend, `apps/api`).

## Responsibilities

- **Auth** — Google Sign-In, Apple Sign-In, and email + password, backed by Supabase Auth. Sessions persist across app launches.
- **Teams** — create a Team (auto-Leader), share Invite Code / QR code, join by code or scan, list Teams with member count and active-Game status.
- **Game creation (Leader)** — name, board size (3×3 / 4×4 / 5×5), start/end dates, board visibility toggle, add/edit/delete Tasks (custom or from a predefined library), shuffle preview, confirm launch.
- **Board (Member)** — view the Board for an active Game, tap Cells to complete Tasks, see completed vs. incomplete Cells, highlighted Bingo lines, rank/points/days-remaining in the header.
- **Task completion** — self-report ("Mark as Complete") with optional photo (camera or library) and text note; a user-set completion date.
- **Leaderboard** — ranked Members by Points, per-Member Bingo progress bar, own-row highlight, top-3 podium, "This Game" / "All Time" toggle.
- **Notifications** — push notifications for Game start, any Bingo scored, 24h-before-end, Board published, new Member joined.
- **Home & navigation** — active-Games carousel, bottom tab bar (Home, My Games, Alerts, Profile), Profile screen.

## Shared domain logic

Board generation, Bingo detection, scoring, and game-state derivation are pure, I/O-free functions shared with the backend (see [`apps/api/README.md`](../api/README.md)). The client uses them for instant local feedback (e.g. shuffle preview, Bingo celebration); the server is the source of truth on write.

The server's `games.state` is authoritative but lags real time by up to 5 minutes (a `pg_cron` job advances it — see [`apps/api/README.md`](../api/README.md#game-state-transitions-ready--active--ended)). Per ticket 07, when this app loads a Game it should call `getGameState(game, now)` locally and, if that disagrees with the fetched `games.state`, re-fetch the Game to pick up the authoritative value — not implemented yet since this app has no code, deferred to whichever ticket scaffolds it.

## Visual identity

- **Tone**: energetic, adventurous, social — a mobile game, not a productivity app.
- **Palette**: deep navy `#1A1F3C` base, amber/gold `#F5A623` primary accent, teal `#2DD4BF` secondary.
- **Iconography**: quest/adventure — flags, compasses, stars, badges.
- Members are called "adventurers" in the UI; the domain term remains Member.

## Testing

No UI or network/component tests in v1 — deferred until backend and domain logic are stable. See [`apps/api/README.md`](../api/README.md#testing) for the shared domain logic test suite this app also relies on.

## Out of scope (v1)

Leader approval / peer voting on Completions, "one cell away" notifications, guest/anonymous mode, task templates/reuse across Games.
