# BingoQuests — API

Backend for BingoQuests, built on [Supabase](https://supabase.com) (Postgres + Auth + Storage + Realtime + Edge Functions).

See the root [`CONTEXT.md`](../../CONTEXT.md) for domain vocabulary and [`.scratch/bingoquest-app/spec.md`](../../.scratch/bingoquest-app/spec.md) for the full spec. Implementation tickets for this app are tracked in [`.scratch/bingoquest-app/issues/`](../../.scratch/bingoquest-app/issues/).

## Responsibilities

- **Schema & RLS** — tables for `profiles`, `teams`, `team_memberships`, `games`, `tasks`, `completions`, `push_tokens`, `predefined_tasks`, each locked down with row-level security so a user only ever sees data for Teams they belong to.
- **Auth** — Google Sign-In, Apple Sign-In, and email + password, via Supabase Auth.
- **Game domain logic** — the pure, I/O-free rule functions (`generateBoardLayout`, `detectBingos`, `calculateScore`, `getGameState`) that both this app and the frontend depend on. No database or network calls; this is the primary test seam for the whole project.
- **Server-side operations** — Team creation/invite/join, Board shuffle preview + Game launch (Draft → Ready), Game state transitions (Ready → Active → Ended), Completions, Leaderboard, and push notification dispatch.
- **Storage** — Completion photos, uploaded to Supabase Storage and referenced by URL.

## Expected layout

```
apps/api/
  supabase/
    migrations/     — schema + RLS as versioned SQL migrations (Supabase CLI)
    functions/       — Edge Functions for server-side operations (launch, state transitions, notifications)
  src/
    domain/          — pure game domain logic + its test suite
  ...
```

## Data model (logical)

- `User` — id, display name, avatar
- `Team` — id, name, invite code, leader id, created at
- `TeamMembership` — team id, user id, joined at
- `Game` — id, team id, name, board size, start date, end date, board visibility toggle, state (`draft` \| `ready` \| `active` \| `ended`)
- `Task` — id, game id, text, board position (row, col) — null until launch
- `Completion` — id, game id, task id, member id, completed at, optional photo URL, optional note text

## Game state machine

`draft → ready` (Leader fills all Task slots and confirms launch) → `active` (start date arrives) → `ended` (end date passes). Completions can only be created while a Game is `active`.

## Notifications

Delivered via Expo Notifications (wraps APNs/FCM): Game goes active, any Member scores a Bingo, 24h before a Game ends, Leader publishes the Board, new Member joins a Team.

## Testing

The Game Domain Logic module (`generateBoardLayout`, `detectBingos`, `calculateScore`, `getGameState`) must be fully unit tested — see [`.scratch/bingoquest-app/issues/03-game-domain-logic.md`](../../.scratch/bingoquest-app/issues/03-game-domain-logic.md) for required cases. No UI or network tests in v1; API/integration tests are deferred until the domain logic is stable.

## Out of scope (v1)

Leader approval / peer voting on Completions, "one cell away" notifications, guest/anonymous mode, in-app chat/reactions, multiple Leaders per Team, removing/kicking Members, editing a Game once launched.
