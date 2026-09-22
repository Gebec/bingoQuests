# 02: Authentication (Google, Apple, email/password)

**What to build:** A user can sign up and sign in using Google, Apple, or email/password. On first sign-in, a `profiles` row is automatically created for them. Their session persists across app launches. This ticket is purely the backend/auth configuration — no React Native UI yet.

**Blocked by:** 01 (schema must exist for the profiles trigger)

**Status:** ready-for-agent

## What to configure in Supabase

- Enable the **Google** OAuth provider in Supabase Auth dashboard; add the OAuth client ID and secret
- Enable the **Apple** OAuth provider; configure the Apple Services ID, team ID, key ID, and private key
- Email/password is enabled by default in Supabase Auth — confirm it is on and configure a sensible password minimum length
- Create a Postgres **function + trigger** on `auth.users` insert: when a new user is created, insert a row into `profiles` with the user's id, display name (from `raw_user_meta_data`), and avatar URL (from `raw_user_meta_data`)

## Session persistence

Supabase's JS/React Native client handles JWT refresh automatically. Confirm the client is initialised with `AsyncStorage` so tokens survive app restarts.

## Acceptance criteria

- [ ] A new user can complete Google sign-in and a `profiles` row is created automatically
- [ ] A new user can complete Apple sign-in and a `profiles` row is created automatically
- [ ] A new user can register with email + password and a `profiles` row is created automatically
- [ ] A returning user's session is restored from storage without requiring re-authentication
- [ ] No `profiles` row is created more than once per user (trigger is idempotent)
- [ ] Auth provider configuration is documented in the project README or `.env.example`
