# 13: Authentication screens

**What to build:** Sign-up/sign-in screens for Google, Apple, and email + password, backed by Supabase Auth (backend already implemented — ticket 02).

**Blocked by:** 12

**Status:** ready-for-agent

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

- [ ] A new user can sign up with email + password and lands on the main tabs
- [ ] The display name entered at sign-up appears on the Profile screen (ticket 15) via the resulting `profiles` row
- [ ] A returning user can sign in with the same email + password
- [ ] An invalid password shows a clear inline error, not a crash or a silent no-op
- [ ] Google and Apple buttons trigger their native/OAuth flow and complete successfully once ticket 02's real credentials are configured
- [ ] Session persists across app restarts for a user who signed in through any of the three methods
