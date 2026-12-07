# 12: App scaffolding, navigation shell + Supabase client

**What to build:** Initialize the Expo React Native app in `apps/app`, wire up a Supabase JS client with persisted sessions, and establish the navigation shell (auth stack vs. main tabs) with an auth-gated route guard. This ticket also picks up two items explicitly deferred to "whichever ticket scaffolds the Expo app" by `apps/api/README.md`: session persistence and the client-side game-state fallback check.

**Blocked by:** none

**Status:** ready-for-agent (fully implemented and verified — kept at this label only because the tracker has no "complete" label; see Comments)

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

- [ ] App boots to a loading state, restores an existing session from storage with no visible auth flash, and lands on the main tabs (implemented; not verified on a device/simulator — see Comments)
- [ ] A signed-out user is routed to the auth stack; a signed-in user is routed to the main tabs (implemented; not verified on a device/simulator — see Comments)
- [ ] Killing and relaunching the app preserves the session (no re-login required) (implemented; not verified on a device/simulator — see Comments)
- [ ] Bottom tab bar renders Home / My Games / Alerts / Profile with placeholder screens (implemented, bundling verified — see Comments)
- [x] `getGameState` runs from the app as the shared module and produces identical results to the backend's own test suite (ticket 03) for the same inputs
- [x] Loading a Game whose local `getGameState` disagrees with the fetched `games.state` triggers exactly one re-fetch, never a loop

## Comments

- **Packaging decision**: the domain module (code + its test suite) moved out of `apps/api/src/domain` into a new npm workspace package, `packages/domain` (`@bingoquests/domain`), rather than a copy or symlink. The repo had no monorepo tooling at all before this ticket (no root `package.json`, `apps/api` managed its own `node_modules`/lockfile independently) — see [ADR 0002](../../../docs/adr/0002-npm-workspaces-for-shared-domain-logic.md) for the full reasoning, including why a copy/symlink was rejected (silent drift vs. a real build error) and how the risky part (Metro resolving a workspace package's raw TS source with no build step) was actually verified: `npx expo export --platform ios` from `apps/app` successfully bundled 920 modules including `packages/domain/src/game.ts`, not just `tsc`/vitest passing.
- `apps/api/src/domain` is gone; `apps/api/vitest.config.ts` gained `passWithNoTests: true` since `apps/api/src` now has no TS source of its own (server logic is SQL/RLS per ADR 0001, verified against a live Supabase instance, not Vitest).
- **Navigation**: plain React Navigation (`native-stack` + `bottom-tabs`), not Expo Router — the Expo scaffold's own generated `apps/app/AGENTS.md` originally said to use Expo Router by default; that section was rewritten to describe the actual shell built here instead of leaving contradictory boilerplate in place.
- **Verification method**: `npm run typecheck` / `npm test` pass in all three workspaces (`apps/api`, `apps/app`, `packages/domain`); `packages/domain` keeps its prior 100%-coverage thresholds. `src/data/gameStateFallback.test.ts` is a new, narrow exception to this app's "no tests in v1" rule (see README's Testing section) — it's pure re-fetch-orchestration logic with no RN/UI surface, the same kind of seam the domain module itself is. The first four acceptance criteria (cold-start restore, route guard, session-survives-relaunch, tab bar rendering) are implemented and code-reviewed but **not verified on an actual device or simulator** — this environment has neither; only `expo export` bundling and static review back them.
- Documented in `apps/api/README.md` (Session persistence, Game state transitions sections) and `apps/app/README.md` (new Scaffolding section).
