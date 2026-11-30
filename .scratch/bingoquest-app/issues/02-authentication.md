# 02: Authentication (Google, Apple, email/password)

**What to build:** A user can sign up and sign in using Google, Apple, or email/password. On first sign-in, a `profiles` row is automatically created for them. Their session persists across app launches. This ticket is purely the backend/auth configuration — no React Native UI yet.

**Blocked by:** 01 (schema must exist for the profiles trigger)

**Status:** ready-for-human (all agent-doable backend work is done and verified; registering the real Google/Apple OAuth apps and dropping credentials into `.env` requires a human with console access — see Comments. Session persistence remains separately blocked on an RN app-scaffolding ticket, not on a human)

## What to configure in Supabase

- Enable the **Google** OAuth provider in Supabase Auth dashboard; add the OAuth client ID and secret
- Enable the **Apple** OAuth provider; configure the Apple Services ID, team ID, key ID, and private key
- Email/password is enabled by default in Supabase Auth — confirm it is on and configure a sensible password minimum length
- Create a Postgres **function + trigger** on `auth.users` insert: when a new user is created, insert a row into `profiles` with the user's id, display name (from `raw_user_meta_data`), and avatar URL (from `raw_user_meta_data`)

## Session persistence

Supabase's JS/React Native client handles JWT refresh automatically. Confirm the client is initialised with `AsyncStorage` so tokens survive app restarts.

## Acceptance criteria

- [ ] A new user can complete Google sign-in and a `profiles` row is created automatically (trigger logic verified against simulated Google-shaped metadata only — needs a real registered OAuth app to verify end to end, see Comments)
- [ ] A new user can complete Apple sign-in and a `profiles` row is created automatically (trigger logic verified against simulated Apple-shaped metadata only — needs a real registered OAuth app to verify end to end, see Comments)
- [x] A new user can register with email + password and a `profiles` row is created automatically
- [ ] A returning user's session is restored from storage without requiring re-authentication
- [x] No `profiles` row is created more than once per user (trigger is idempotent)
- [x] Auth provider configuration is documented in the project README or `.env.example`

## Comments

- Implemented the `profiles` auto-creation trigger as `apps/api/supabase/migrations/20260929065546_add_profile_creation_trigger.sql`: a `handle_new_user()` function (`SECURITY DEFINER` — required, since `profiles` RLS has no INSERT policy for the `authenticated` role) + `on_auth_user_created` trigger on `auth.users` insert, reading display name and avatar from `raw_user_meta_data` with provider-specific key fallbacks (`full_name`/`name`, `avatar_url`/`picture`) and falling back to the email's local part when no name is supplied. The insert is `ON CONFLICT (id) DO NOTHING`; combined with `profiles.id` being a primary key and the trigger being `AFTER INSERT` (fires at most once per `auth.users` row), a second attempt to create the same profile can never produce a duplicate or an error.
- Verified against a local Supabase instance (`supabase db reset` + `supabase start`, Docker):
  - **Email/password**: drove the real flow end to end via `POST /auth/v1/signup` against the local GoTrue API (not a raw table insert) — got back a real session (access + refresh token), confirmed the trigger created the matching `profiles` row, and confirmed `POST /auth/v1/token?grant_type=refresh_token` successfully re-issues an access token from the stored refresh token (the server-side half of "returning user's session is restored without re-authentication").
  - **Google/Apple**: no real OAuth app exists to sign in through, so these were verified by simulating `auth.users` inserts shaped like each provider's `raw_user_meta_data` (Google: `full_name`/`avatar_url`; Apple: `name`/`picture`) and confirming the trigger's fallback chain picks the right keys. This proves the trigger's logic is correct for those metadata shapes, not that a real Google/Apple sign-in succeeds — leaving those two acceptance boxes unchecked until a human registers the real OAuth apps (see below).
  - Local stack torn down after verification; no state persists outside the migration file.
- Enabled and wired up `[auth.external.google]` and `[auth.external.apple]` in `apps/api/supabase/config.toml`, both reading `client_id`/`secret` from env vars (`env(...)` substitution) rather than hardcoding anything, with per-field comments matching the file's existing convention. Bumped `minimum_password_length` from 6 to 8 (email/password was already enabled by default).
- Added `apps/api/.env.example` documenting the four required env vars and gitignored `apps/api/.env`. Documented the actual Google Cloud Console / Apple Developer portal steps to obtain those values, plus the `supabase config push` workflow to sync `config.toml` auth settings to the hosted project, in `apps/api/README.md` under a new **Auth** section. Added a `config:push` script to `apps/api/package.json`.
- **Not implementable in this ticket**: registering real OAuth apps in Google Cloud Console and the Apple Developer portal requires a human with account access to those consoles — this ticket wires up everything on the code/config side and documents the exact steps, but the actual client IDs/secrets are not something an agent can obtain. The Google/Apple sign-in acceptance criteria are left unchecked for that reason; only the trigger's *logic* is verified for those two providers, per above.
- Session persistence (`AsyncStorage`) is frontend work and `apps/app` has no code yet (no Expo project scaffolded) — left unchecked and documented in `apps/api/README.md` as deferred to whichever ticket scaffolds the RN app. The server-side mechanics it depends on (issuing and refreshing a session via the real Auth API) are verified above.
