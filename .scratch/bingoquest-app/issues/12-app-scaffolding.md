# 12: App scaffolding, navigation shell + Supabase client

**What to build:** Initialize the Expo React Native app in `apps/app`, wire up a Supabase JS client with persisted sessions, and establish the navigation shell (auth stack vs. main tabs) with an auth-gated route guard. This ticket also picks up two items explicitly deferred to "whichever ticket scaffolds the Expo app" by `apps/api/README.md`: session persistence and the client-side game-state fallback check.

**Blocked by:** none

**Status:** ready-for-agent

## Scaffolding

- Initialize the Expo app under `apps/app` (TypeScript template)
- Folder structure for screens, navigation, Supabase client, and shared domain logic (see below)
- `.env.example` committed with `EXPO_PUBLIC_SUPABASE_URL` / `EXPO_PUBLIC_SUPABASE_ANON_KEY`; `.env` gitignored

## Supabase client & session persistence

`apps/api/README.md`'s Auth section flags this as deferred "to whichever ticket scaffolds the Expo app" — this is that ticket.

- `createClient` configured with an `AsyncStorage`-backed storage adapter (`@react-native-async-storage/async-storage`), `persistSession: true`, `autoRefreshToken: true`, `detectSessionInUrl: false`
- On cold start, the session is restored from storage before the first screen renders (a loading/splash state covers the gap)

## Navigation shell

- Auth stack (sign-in/sign-up — screens built out in ticket 13)
- Main app: bottom tab navigator with Home, My Games, Alerts, Profile (placeholder screens here; built out in tickets 15, 20, 22)
- Route guard: no session → auth stack; valid session → main tabs; guard re-evaluates on every auth state change (`supabase.auth.onAuthStateChange`)

## Shared domain logic + client-side game-state fallback

`apps/api/README.md`'s Game state transitions section defers this exact behavior to whichever ticket scaffolds the app — same deferral, same ticket.

- The pure domain module (`generateBoardLayout`, `detectBingos`, `calculateScore`, `getGameState` — ticket 03, `apps/api/src/domain/game.ts`) must be usable from `apps/app` as the same code, not a reimplementation. Decide and document the packaging approach (e.g. a shared workspace package, or a symlink/copy step with a comment pointing back to the source of truth) — pick whichever fits the monorepo's existing tooling.
- Whenever the app loads a Game, call `getGameState(game, now)` locally; if it disagrees with the fetched `games.state`, re-fetch the Game once to pick up the authoritative value (per ticket 07's note: the server lags real time by up to 5 minutes between `pg_cron` runs).

## Acceptance criteria

- [ ] App boots to a loading state, restores an existing session from storage with no visible auth flash, and lands on the main tabs
- [ ] A signed-out user is routed to the auth stack; a signed-in user is routed to the main tabs
- [ ] Killing and relaunching the app preserves the session (no re-login required)
- [ ] Bottom tab bar renders Home / My Games / Alerts / Profile with placeholder screens
- [ ] `getGameState` runs from the app as the shared module and produces identical results to the backend's own test suite (ticket 03) for the same inputs
- [ ] Loading a Game whose local `getGameState` disagrees with the fetched `games.state` triggers exactly one re-fetch, never a loop
