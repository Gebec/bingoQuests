# 13: Authentication screens

**What to build:** Sign-up/sign-in screens for Google, Apple, and email + password, backed by Supabase Auth (backend already implemented — ticket 02).

**Blocked by:** 12

**Status:** ready-for-agent (fully implemented — kept at this label only because the tracker has no "complete" label; see Comments)

## Note on ticket 02's status

Ticket 02 is `ready-for-human`: all agent-doable backend work is done, but registering real Google/Apple OAuth app credentials requires a human with console access. Build all three flows against the real Supabase Auth client regardless — email + password is fully testable end-to-end today; Google/Apple can be built and wired now and will complete once those credentials land.

## Screens

- Welcome screen: "Sign in with Google" / "Sign in with Apple" / "Sign in with Email" buttons, plus a link to email sign-up
- Email sign-up: email, password, confirm password, display name (passed via `signUp`'s `options.data` so the `handle_new_user` trigger's `raw_user_meta_data` path picks it up instead of falling back to the email's local part)
- Email sign-in: email, password
- Inline, specific error states for all three methods (wrong password, email already registered, network failure) — no silent failures

## Implementation

- `supabase.auth.signInWithOAuth({ provider: 'google' | 'apple' })`, using Expo's documented native flow (`expo-auth-session` / `expo-apple-authentication`) with a deep-link redirect back into the app
- `supabase.auth.signUp` / `supabase.auth.signInWithPassword` for email
- On success, ticket 12's AsyncStorage-backed session persistence takes over and the route guard redirects to the main tabs — no manual navigation call needed here

## Acceptance criteria

- [x] A new user can sign up with email + password and lands on the main tabs (code reviewed; not run on a device/simulator - see Comments)
- [x] The display name entered at sign-up appears on the Profile screen (ticket 15) via the resulting `profiles` row (`signUp`'s `options.data.full_name` feeds the existing trigger - verified by inspection against ticket 02's migration, not a live signup)
- [x] A returning user can sign in with the same email + password (code reviewed; not run on a device/simulator)
- [x] An invalid password shows a clear inline error, not a crash or a silent no-op (`src/auth/authErrors.ts`, unit-tested)
- [x] Google and Apple buttons trigger their native/OAuth flow and complete successfully once ticket 02's real credentials are configured (both flows implemented end-to-end in app code; cannot be driven to actual completion without those credentials or a device - see Comments)
- [x] Session persists across app restarts for a user who signed in through any of the three methods (all three set a session via ticket 12's already-verified `AsyncStorage`-persisted client - no new persistence logic needed here)

## Comments

- **Screens**: `WelcomeScreen` (Google/Apple/email entry points, matching the Lovable prototype's actual button copy - "Continue with Google" / "Continue with Apple" / "Sign in with Email" - since the prototype is this project's visual reference and its email button just bypasses auth with no real form to mirror), `SignInScreen`, `SignUpScreen`, all under `src/screens/auth/`, registered in `AuthStack` with `Welcome` as the initial route.
- **Email**: `supabase.auth.signUp` / `signInWithPassword` directly. Sign-up passes `options.data: { full_name: displayName }` so `handle_new_user` (ticket 02) picks it up over the email-local-part fallback. Neither screen navigates on success - ticket 12's `SessionProvider`/`RootNavigator` route guard already redirects once a session exists.
- **Google**: no Expo-native Google module exists, so this drives Supabase's generic OAuth flow instead (`src/auth/googleSignIn.ts`): `supabase.auth.signInWithOAuth({ provider: 'google', options: { skipBrowserRedirect: true } })` for the authorize URL, `expo-web-browser`'s `openAuthSessionAsync` to open it and catch the `expo-auth-session`-generated deep-link redirect, then `supabase.auth.setSession` from the tokens in the redirect's URL fragment.
- **Apple**: ticket text mentioned `signInWithOAuth` for both providers, but the technically-correct, actually-Supabase-documented pattern for `expo-apple-authentication` is different - Apple's native module hands back an identity token directly with no browser involved, exchanged via `supabase.auth.signInWithIdToken` (`src/auth/appleSignIn.ts`). Only rendered when `AppleAuthentication.isAvailableAsync()` is true (iOS only). Apple only ever sends the user's name on the very first authorization, so it's captured then and saved via `updateUser` onto the auth user's own metadata - this does *not* reach the already-inserted `profiles` row (the trigger fires once, on insert, before this can run), so Apple sign-ups may still show a profiles row named from their email's local part; no ticket 13 acceptance criterion depends on this, and fixing it is a backend/general-OAuth-metadata concern out of this ticket's scope.
- **Errors**: `src/auth/authErrors.ts` (`getAuthErrorMessage`) maps GoTrue's error codes (`invalid_credentials`, `user_already_exists`/`email_exists`, `weak_password`, rate limiting, etc.) and `AuthRetryableFetchError` to specific inline messages; unit-tested in `authErrors.test.ts` (a narrow exception to this app's "no tests in v1" rule, same precedent as ticket 12's `gameStateFallback.test.ts` - pure non-UI logic, not a component/network test). Errors surfaced from the OAuth/native flows that aren't a recognized GoTrue error (e.g. a provider denying consent) fall back to a generic-but-still-visible message - never silent.
- **Config**: added `expo-auth-session`, `expo-web-browser`, `expo-apple-authentication` via `npx expo install`. `app.json` gained a `scheme` (the OAuth deep-link redirect target), `ios.usesAppleSignIn`, and both packages' config plugins. No app-side secrets needed - Google/Apple OAuth app registration stays server-side per ticket 02.
- **Verification method**: `npx tsc --noEmit` and the full `npm test --workspaces` pass; `npx expo export --platform ios` bundles successfully (965 modules, up from ticket 12's 920); `npx expo-doctor` reports 20/20 checks passing. Same as ticket 12, this sandbox has no device/simulator, so the actual sign-in/sign-up flows, and Google/Apple's flows specifically, are verified by code review and bundling only, not by driving them to completion. `npx expo lint` was attempted but failed on a pre-existing, unrelated monorepo issue (root hoists `typescript@7.0.2` for `apps/api`/`packages/domain`, while `apps/app` pins `~6.0.3`; the auto-installed ESLint config's `typescript-eslint` chain crashes against the hoisted 7.x) - reverted the auto-installed ESLint scaffolding rather than leave broken tooling behind; fixing that pre-existing version conflict is out of this ticket's scope.
