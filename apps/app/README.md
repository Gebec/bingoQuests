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

## Scaffolding (ticket 12)

- `src/lib/supabase.ts` — the Supabase JS client, configured with an `AsyncStorage`-backed storage adapter, `persistSession: true`, `autoRefreshToken: true`, `detectSessionInUrl: false` (there's no URL bar in RN to parse a session out of).
- `src/auth/SessionProvider.tsx` — restores the persisted session before the first screen renders (`src/screens/LoadingScreen.tsx` covers the gap) and re-evaluates on every `supabase.auth.onAuthStateChange` event.
- `src/navigation/` — `RootNavigator` is the route guard (no session → `AuthStack`, valid session → `MainTabs`); `MainTabs` is the bottom tab navigator (Home, My Games, Alerts, Profile — placeholder screens in `src/screens/main/`, built out in tickets 15/20/22); `AuthStack` holds Welcome (Google/Apple/email entry points), Sign In, and Sign Up (ticket 13).
- `metro.config.js` — points Metro at the workspace root so it can resolve `@bingoquests/domain` (see **Shared domain logic** below).
- `.env.example` — copy to `.env` (gitignored) and fill in `EXPO_PUBLIC_SUPABASE_URL` / `EXPO_PUBLIC_SUPABASE_ANON_KEY` from a local `supabase status` (run from `apps/api`).

## Authentication (ticket 13)

- `src/screens/auth/` — `WelcomeScreen` (Google/Apple/email entry points), `SignInScreen`, `SignUpScreen`, all against the real Supabase Auth client. Every method surfaces a specific inline error via `src/auth/authErrors.ts` (`getAuthErrorMessage`) rather than failing silently.
- `src/auth/googleSignIn.ts` — Google's generic web-based OAuth flow (`supabase.auth.signInWithOAuth`), since there's no Expo-native Google module: opens the consent page with `expo-web-browser`'s `openAuthSessionAsync` and recovers the session from the `expo-auth-session`-generated deep-link redirect.
- `src/auth/appleSignIn.ts` — Apple's native `expo-apple-authentication` credential flow (no browser involved), exchanged for a Supabase session via `signInWithIdToken`. Apple only returns the user's name on their very first authorization, so it's captured then and saved with `updateUser`.
- Both OAuth providers are wired up end-to-end in app code now and will complete once ticket 02's real Google/Apple credentials land in the Supabase project; email + password is fully functional today.
- `app.json` gained `scheme` (OAuth deep-link redirect target), `ios.usesAppleSignIn`, and the `expo-web-browser` / `expo-apple-authentication` config plugins.
- `expo-apple-authentication` has native code, so (per `AGENTS.md`'s Rules section) testing Apple sign-in on a device needs a development build (`npx expo run:ios`) - Expo Go doesn't bundle it.
- `WelcomeScreen` reproduces the Lovable prototype's actual layout (wordmark, hero graphic, headline/tagline copy, button styling) rather than approximating it - colors, fonts, spacing, and the icon set were read directly from the prototype's rendered CSS/DOM, not guessed from the screenshot. `SignInScreen`/`SignUpScreen` have no prototype screens to match (its own "Sign in with Email" bypasses auth), so they reuse the same type scale, palette, and button/input treatment the Welcome screen established instead.

## Shared domain logic

Board generation, Bingo detection, scoring, and game-state derivation are pure, I/O-free functions in [`packages/domain`](../../packages/domain) (`@bingoquests/domain`), an npm workspace package shared with the backend — see [ADR 0002](../../docs/adr/0002-npm-workspaces-for-shared-domain-logic.md) for why this is a workspace package rather than a copy or symlink, and [`apps/api/README.md`](../api/README.md) for the backend's own (SQL-ported) mirror of this logic. The client uses them for instant local feedback (e.g. shuffle preview, Bingo celebration); the server is the source of truth on write.

The server's `games.state` is authoritative but lags real time by up to 5 minutes (a `pg_cron` job advances it — see [`apps/api/README.md`](../api/README.md#game-state-transitions-ready--active--ended)). Per ticket 07, when this app loads a Game it calls `getGameState(game, now)` locally and, if that disagrees with the fetched `games.state`, re-fetches the Game once to pick up the authoritative value — implemented in `src/data/gameStateFallback.ts`.

## Visual identity

- **Tone**: energetic, adventurous, social — a mobile game, not a productivity app.
- **Palette**: deep navy `#1A1F3C` base, amber/gold `#F5A623` primary accent, teal `#2DD4BF` secondary (`src/theme/colors.ts`).
- **Typography**: Nunito (black weight) for display/headlines, Plus Jakarta Sans for body/UI text (`src/theme/fonts.ts`) — matches the Lovable prototype's `--font-display`/`--font-sans`, confirmed by inspecting its rendered CSS. Loaded once at the app root (`App.tsx`'s `useAppFonts`) before anything renders.
- **Iconography**: quest/adventure — flags, compasses, stars, badges. Implemented with `lucide-react-native` (the same icon set the prototype uses), e.g. `src/screens/auth/QuestHeroIcon.tsx`.
- Members are called "adventurers" in the UI; the domain term remains Member.

## Testing

No UI or network/component tests in v1 — deferred until backend and domain logic are stable. The one exception is non-UI data-loading logic, such as `src/data/gameStateFallback.test.ts` (`npm test -w apps/app`, vitest). See [`packages/domain`](../../packages/domain) for the shared domain logic test suite this app also relies on.

## Out of scope (v1)

Leader approval / peer voting on Completions, "one cell away" notifications, guest/anonymous mode, task templates/reuse across Games.
