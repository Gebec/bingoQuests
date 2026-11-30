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

## Auth

New users can sign up/in with Google, Apple, or email + password (Supabase Auth). On first sign-in, a database trigger (`handle_new_user`, in the `add_profile_creation_trigger` migration) fires on `auth.users` insert and creates the matching `profiles` row — display name and avatar are pulled from `raw_user_meta_data` (falling back to the email's local part when a provider doesn't supply a name), and the insert is `ON CONFLICT (id) DO NOTHING` so it can never create a duplicate.

### OAuth provider setup

Provider config lives in `supabase/config.toml` (`[auth.external.google]`, `[auth.external.apple]`) and reads secrets from environment variables — copy `.env.example` to `.env` and fill it in, then run `npm run config:push` (`supabase config push`) to sync it to the linked hosted project. `.env` is gitignored; never commit real credentials.

- **Google**: create an OAuth 2.0 Client ID in [Google Cloud Console](https://console.cloud.google.com/apis/credentials) (APIs & Services → Credentials). Add the Supabase project's callback URL (`https://<project-ref>.supabase.co/auth/v1/callback`) as an authorized redirect URI. Set `SUPABASE_AUTH_EXTERNAL_GOOGLE_CLIENT_ID` / `_SECRET`.
- **Apple**: register a Services ID for "Sign in with Apple" in the [Apple Developer portal](https://developer.apple.com/account/resources/identifiers/list/serviceId), associate it with the app's bundle ID, and add the same Supabase callback URL as a return URL. Generate a private key (.p8) for the Services ID, note its Team ID and Key ID, then generate the `secret` as a JWT signed with that key (Apple's documented ES256 client-secret format — see [Supabase's Apple guide](https://supabase.com/docs/guides/auth/social-login/auth-apple)). Set `SUPABASE_AUTH_EXTERNAL_APPLE_CLIENT_ID` / `_SECRET`. Apple caps the secret's validity at 6 months, so it must be regenerated and re-pushed periodically.
- Email/password is enabled by default; `minimum_password_length` is set to 8 in `config.toml`.

### Session persistence (frontend, tracked separately)

The client must initialise the Supabase JS client with an `AsyncStorage`-backed storage adapter so sessions survive app restarts. `apps/app` has no code yet (see its README), so this is deferred to whichever ticket scaffolds the Expo app — that ticket must wire this up.

## Notifications

Delivered via Expo Notifications (wraps APNs/FCM): Game goes active, any Member scores a Bingo, 24h before a Game ends, Leader publishes the Board, new Member joins a Team.

## Testing

The Game Domain Logic module (`generateBoardLayout`, `detectBingos`, `calculateScore`, `getGameState`) lives in [`src/domain/game.ts`](./src/domain/game.ts) and is fully unit tested in `src/domain/game.test.ts` — see [`.scratch/bingoquest-app/issues/03-game-domain-logic.md`](../../.scratch/bingoquest-app/issues/03-game-domain-logic.md) for the required cases. No UI or network tests in v1; API/integration tests are deferred until the domain logic is stable.

Tests run on [Vitest](https://vitest.dev):

```bash
npm test          # run the suite once
npm run test:watch
npm run test:coverage  # enforces 100% coverage of src/ (fails below threshold)
npm run typecheck
```

Two notes on the domain module's interface, both resolving ambiguities in the spec:

- `generateBoardLayout` takes an optional `random` function (defaults to `Math.random`) so callers can inject a seeded generator — that is what makes the shuffle reproducible in tests. It throws if `taskCount` exceeds the Board's Cell count, rather than silently dropping Tasks.
- `getGameState` takes `boardGenerated` alongside the dates, matching `CONTEXT.md`'s own wording for the Draft → Ready transition ("board generated"). Draft is not date-derivable (a Draft Game still has a start date, and the schema has `start_date NOT NULL`), so the caller supplies this directly — it's derivable from whether the Game's Tasks have board positions assigned. Start date is inclusive, end date exclusive; `CONTEXT.md`'s Game States section is worded to match.

## Out of scope (v1)

Leader approval / peer voting on Completions, "one cell away" notifications, guest/anonymous mode, in-app chat/reactions, multiple Leaders per Team, removing/kicking Members, editing a Game once launched.
