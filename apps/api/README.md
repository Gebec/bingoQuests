# BingoQuests — API

Backend for BingoQuests, built on [Supabase](https://supabase.com) (Postgres + Auth + Storage + Realtime + Edge Functions).

See the root [`CONTEXT.md`](../../CONTEXT.md) for domain vocabulary and [`.scratch/bingoquest-app/spec.md`](../../.scratch/bingoquest-app/spec.md) for the full spec. Implementation tickets for this app are tracked in [`.scratch/bingoquest-app/issues/`](../../.scratch/bingoquest-app/issues/).

## Responsibilities

- **Schema & RLS** — tables for `profiles`, `teams`, `team_memberships`, `games`, `tasks`, `completions`, `push_tokens`, `predefined_tasks`, each locked down with row-level security so a user only ever sees data for Teams they belong to.
- **Auth** — Google Sign-In, Apple Sign-In, and email + password, via Supabase Auth.
- **Game domain logic** — the pure, I/O-free rule functions (`generateBoardLayout`, `detectBingos`, `calculateScore`, `getGameState`) that both this app and the frontend depend on. No database or network calls; this is the primary test seam for the whole project.
- **Server-side operations** — Team creation/invite/join, Board shuffle preview + Game launch (Draft → Ready), Game state transitions (Ready → Active → Ended), Completions, Leaderboard, and push notification dispatch.
- **Storage** — Completion photos, uploaded to Supabase Storage and referenced by path; read back as freshly-signed URLs.

## Expected layout

```
apps/api/
  supabase/
    migrations/     — schema + RLS as versioned SQL migrations (Supabase CLI)
    functions/       — Edge Functions, for the rare operation that needs one
  src/
    domain/          — pure game domain logic + its test suite
  ...
```

Server-side operations that are pure reads/writes against RLS-protected tables are implemented as Postgres functions (RPC via `supabase-js`'s `.rpc()`), not Edge Functions — see **Teams** below for why. `supabase/functions/` stays reserved for anything that genuinely needs an external call or a non-SQL runtime — as of ticket 09's `list-completions` (see **Completion photo storage** below), the first operation that actually does.

## Data model (logical)

- `User` — id, display name, avatar
- `Team` — id, name, invite code, leader id, created at
- `TeamMembership` — team id, user id, joined at
- `Game` — id, team id, name, board size, start date, end date, board visibility toggle, state (`draft` \| `ready` \| `active` \| `ended`)
- `Task` — id, game id, text, board position (row, col) — null until launch
- `Completion` — id, game id, task id, member id, completed at, optional photo (stored as a Storage path, read back as a signed URL), optional note text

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

## Teams

Create/join/list/get are implemented as Postgres functions in the `add_teams_operations` migration, called via `supabase.rpc(...)`: `create_team`, `join_team_by_invite_code`, `list_my_teams`, `get_team_by_id`. Chosen over Supabase Edge Functions — confirmed with the user — because none of these operations need anything beyond SQL/RLS, and it avoids standing up a second runtime (Deno) and test strategy before any operation actually needs one; see [ADR 0001](../../docs/adr/0001-teams-operations-as-postgres-rpc.md) and [`.scratch/bingoquest-app/issues/04-teams-api.md`](../../.scratch/bingoquest-app/issues/04-teams-api.md) for the full reasoning.

- Invite codes are 4 alphanumeric chars + `-` + 4 alphanumeric chars (e.g. `BQST-4X7K`), matching `CONTEXT.md` and the ticket's own example — the ticket's prose ("4 uppercase alpha chars") contradicted both and was treated as the error. Uniqueness on `invite_code` is a case-insensitive unique index (`upper(invite_code)`), matching the case-insensitive lookup in `join_team_by_invite_code` — this superseded ticket 01's plain `unique` constraint, which didn't guarantee what that lookup assumes.
- `create_team` and `join_team_by_invite_code` are `SECURITY DEFINER` (each only ever writes a row scoped to `auth.uid()`, so this isn't a privilege escalation): `create_team` needs it because Postgres filters an `INSERT ... RETURNING` through the table's SELECT policy, and the leader isn't a Team member yet at that exact instant (the membership insert is the next statement); `join_team_by_invite_code` needs it to look up a Team by code before the caller is a member. `list_my_teams` and `get_team_by_id` are plain `SECURITY INVOKER`, so RLS is what actually enforces "members only" for those two.
- The `teams_select` RLS policy from the schema migration (01) was tightened from "any authenticated user" to "members only" in this ticket, now that the join flow no longer depends on it — see the `add_teams_operations` migration for details.
- Tested against a local Supabase instance with real signed-up users calling the RPCs over HTTP (not as the Postgres superuser), the same way issues 01/02 were verified — this is genuinely integration behavior (RLS, a real unique-constraint collision retry), not something a pure-function Vitest suite can exercise.

## Game creation + Tasks (Draft)

Following [ADR 0001](../../docs/adr/0001-teams-operations-as-postgres-rpc.md), extended for a reason that ADR doesn't itself cover: Create Game, List Tasks, and Browse Predefined Task Library need no new code at all — ticket 01's existing RLS (`games_insert_leader`, `tasks_select_team_member`, `predefined_tasks_select_all`) already covers them as plain REST calls, category filtering on the predefined library included. The Task mutations DO get new functions in `add_game_task_operations`, but not because RLS fails to authorize them (it already does) — because an RLS rejection is an opaque `42501` on INSERT, and silently matches zero rows with no error at all on UPDATE/DELETE, both of which fail this ticket's explicit "clear error" requirement.

- `get_game_by_id(_game_id)` returns the Game plus its Tasks and two derived fields: `slots_remaining` (the board's Cell count minus the Task count) and `launch_ready` (`slots_remaining = 0`). `add_task`/`delete_task`/`update_task_text` each return this same shape, so the client never needs a second round-trip after a mutation. `launch_ready` is deliberately not the `ready` state value — `CONTEXT.md` defines Ready as including board generation (ticket 06), which hasn't happened yet here; `launch`/`launch_ready` aren't in `CONTEXT.md`'s glossary table today (though "launch" already appears in `spec.md` and elsewhere in this README) — a glossary gap worth closing, not silently invented.
- `add_task`/`delete_task`/`update_task_text` are `SECURITY INVOKER` and add an explicit Leader + draft-state check before touching anything. For UPDATE/DELETE this Leader check is genuinely redundant with RLS (`tasks_delete_leader`/`tasks_update_leader`), just friendlier; for both, RLS has no concept of Game state at all, so the draft-state check is its *only* enforcement, not a backup.
- `add_task` enforces the draft-only restriction too, even though the ticket's own "Add Task" operation doesn't repeat the line "Only allowed while Game is in draft state" that Delete/Edit Task have — board positions are assigned once, at launch (ticket 06), from the Task count at that moment, so allowing an add afterward would desync the Board from the Game Domain Logic module (ticket 03), which treats `taskCount` as fixed per Game.
- `add_task` takes a row lock (`for update`) on the Game, acquired only *after* the Leader check passes, to close a real race: two concurrent `add_task` calls for the same Game could otherwise both pass the slot-count check before either commits, overshooting the board's Cell count with nothing to catch it (unlike ticket 04's invite-code collision, there's no unique constraint here). The lock is deliberately a separate statement from the initial lookup: combining them meant `SELECT ... FOR UPDATE` also required the table's UPDATE policy to pass, which the initial, unauthenticated-yet lookup can't guarantee — a non-Leader's call failed silently into a misleading "Game not found" instead of reaching the "Only the Team Leader..." error. Taking the lock after the Leader check avoids that. Verified live: two genuinely concurrent `add_task` calls for the last open slot — one succeeds, one gets the slot-count error, final count is exactly the Cell count.
- `games_insert_leader`'s RLS policy (ticket 01) checked leadership but never constrained `state`, so a Leader's direct insert could set any state — tightened to `with check (is_team_leader(...) and state = 'draft')` so "a Leader can create a Game in draft state" is actually guaranteed, not incidental.

## Board generation + Game launch (Draft → Ready)

Implemented as Postgres functions in the `add_board_launch_operations` migration, following ADR 0001: `shuffle_board_preview`, `launch_game`, `get_board`, plus a `generate_board_layout` helper.

- `generate_board_layout(_task_count, _board_size)` is a `plpgsql` port of `generateBoardLayout` in [`src/domain/game.ts`](./src/domain/game.ts) (ticket 03) — Postgres can't call the TS module directly, so the same Fisher-Yates-from-the-end shuffle is re-implemented position-for-position in SQL, the same "mirror the TS logic in SQL" precedent `board_cell_count` (ticket 05) already set for the board-size → Cell-count mapping.
- `shuffle_board_preview(_game_id)` is Leader-only and draft-only (the latter isn't in the ticket's own validation list for this operation, but "called by the Leader before confirming launch" only makes sense pre-launch, same reasoning as `add_task`'s draft-only check beyond its ticket's literal text) and never writes — it only reads `games`/`tasks` and calls `generate_board_layout`, so two calls return independently-shuffled (and typically different) layouts for the same Task set, without touching the database.
- `launch_game(_game_id)` validates draft state, Leader, and that Task count exactly matches the board's Cell count, then assigns every Task's `(board_row, board_col)` in one `update ... from` statement — atomic by construction — and flips `games.state` to `ready`. Like `add_task`, the row lock is taken only after the Leader check passes (so the lock itself doesn't hit the `games_update_leader` RLS ordering trap for a non-Leader caller); unlike `add_task`, the Game row is re-selected (not just locked) afterward and `state` is re-checked against that fresh read, closing a race where a concurrent launch committed between the first read and the lock being granted.
- `get_board(_game_id)` enforces the Board-visibility rule: a non-Leader Member gets `403` (via `raise sqlstate 'PT403'`, PostgREST's documented convention for sending a specific HTTP status rather than its default `400`) when the Game is `ready` with `board_visible_before_start = false`; Leaders are always exempt, and `active`/`ended` Games are always visible to all Members.
- `tasks_select_team_member`'s RLS policy (ticket 01) is tightened to enforce that same visibility rule at the row level, not just inside `get_board` — defense-in-depth against a direct REST read of `tasks` bypassing the function. This is broader than the ticket's "Read Board" operation strictly asked for (it also affects any other query against `tasks`, including `get_game_by_id` from ticket 05), with one known side effect: `get_game_by_id`'s `slots_remaining`/`launch_ready` fields will under-count for a non-Leader Member viewing a `ready` Game with a hidden Board, since the Task rows feeding those counts are RLS-filtered. Judged low-impact (those fields are primarily meaningful pre-launch, when visibility never restricts anything) and not fixed here — a gap worth closing if `get_game_by_id` becomes a Member-facing call for already-launched Games.
- Verified against a local Supabase instance with real signed-up Leader/Member users over HTTP, same as tickets 04/05: shuffle previews differ and don't persist; launch with unfilled slots errors clearly; a launched Board has every Task's position set, no duplicates; a Member gets `403` on a hidden `ready` Board (both via `get_board` and a direct REST read of `tasks`) and success once visible, active, or ended; the Leader can always read it.

## Game state transitions (Ready → Active → Ended)

Implemented in the `add_game_state_transitions` migration: a `pg_cron` job, not client-side logic, is the source of truth for when a Game crosses `ready → active` or `active → ended` — the ticket's explicit reason being that client clocks/app-open timing shouldn't decide this.

- `advance_game_states()` runs two single `update ... where` statements (one per transition, per the ticket), scheduled via `cron.schedule('advance-game-states', '*/5 * * * *', ...)` against the `pg_cron` extension (enabled in this same migration). Both updates are naturally idempotent and error-free on zero matching rows, and running them in sequence means a Game whose start _and_ end date are both already past (e.g. after extended downtime) correctly catches up `ready → active → ended` in the same run rather than getting stuck.
- The function is plain `SECURITY INVOKER`: `pg_cron` runs it as `postgres` (the migration role that calls `cron.schedule`), which already bypasses RLS as a superuser, so `DEFINER` would add nothing. Calling it manually as an ordinary authenticated user is harmless for the same reason `add_task`'s locking is safe — the `games_update_leader` RLS still gates each row, and the date comparisons are real, not caller-supplied, so there's nothing to spoof by triggering it early.
- Verified against a local Supabase instance: confirmed the extension and job are registered (`pg_extension`, `cron.job`), that the real schedule fires on its own 5-minute mark with a `succeeded` row in `cron.job_run_details`, and — via directly-seeded `ready`/`active`/`draft` Games — that both transitions fire correctly, a `draft` Game is left untouched, a fully-past Game catches up both transitions in one call, and repeated calls stay idempotent.
- The Completion gate ("Completions can only be inserted when the Game is `active`") is enforced by tightening `completions_insert_own` RLS (ticket 01) with an `exists (... g.state = 'active')` clause, per this ticket's own "enforced by an RLS policy ... not just application logic" — unlike tickets 05/06's mutation functions, no wrapper function is added here, since a `42501` RLS rejection already satisfies this ticket's "clear error (not a 500)" criterion (PostgREST maps it to `403`). Ticket 08 (Completions API), which is blocked by this one, explicitly defers to "RLS / trigger from ticket 07" for this exact check rather than redoing it — a friendlier wrapper, if wanted, belongs there, for the same reason it belongs in ticket 08 and not here: the Completion *insert itself* (member_id, scoring, Bingo detection) doesn't exist as an operation yet.
- The ticket's "Client-side fallback" (call `getGameState(game, now)` on load, re-fetch if it disagrees with `games.state`) isn't implemented here — `apps/app` has no code yet (see its README), so, like the session-persistence item noted earlier in this README, it's deferred to whichever ticket scaffolds the Expo app.

## Completions API

Implemented in the `add_completions_api` migration: `submit_completion`, plus `board_lines`/`detect_member_bingo_lines`/`member_score` helpers. List Completions and Get My Completions need no new code — `completions_select_team_member` RLS (ticket 01) already covers both as plain REST reads ("Team members can read all Completions" / a filter down to `?member_id=eq.<self>`); "grouped by member" is a client-side concern over the same flat rows, same precedent as ticket 05's reads needing nothing new.

- `board_lines`/`detect_member_bingo_lines`/`member_score` are `plpgsql` ports of `detectBingos`/`calculateScore` in [`src/domain/game.ts`](./src/domain/game.ts) (ticket 03) — Postgres can't call the TS module directly, so each is re-implemented position-for-position in SQL, the same "mirror the TS logic in SQL" precedent `board_cell_count` (ticket 05) and `generate_board_layout` (ticket 06) already set. `detect_member_bingo_lines` and `member_score` both take an explicit `_member_id` (not `auth.uid()` internally), so ticket 10's Leaderboard can reuse them for any Team Member, not just the caller — `completions_select_team_member` already gates by the caller's own Team membership, not by whose completions each row belongs to, so this doesn't need its own extra check.
- `submit_completion(_game_id, _task_id, _completed_at, _note, _photo_url)` always writes `member_id = auth.uid()` — never a parameter — so "submit on behalf of another Member" has no path through this function at all; a direct REST insert is still the RLS tightening below's job. It gives friendlier errors than bare RLS for a non-`active` Game and a duplicate `(task_id, member_id)` ("You have already completed this Task"), same reasoning as tickets 05/06's own mutation functions. Newly-achieved Bingos are found by calling `detect_member_bingo_lines` once before the insert and once after, then diffing — exactly what `detectBingos`'s own doc comment in `game.ts` prescribes ("there is no notion of 'newly' vs 'already' detected inside this module"; that's the caller's job). Score is never stored — derived on every call, per the ticket's own "Scoring note".
- `completions_insert_own` RLS (tickets 01, tightened again in 07 for the active-state gate) is tightened a second time here to also require Team membership of the Game's Team — a pre-existing gap from ticket 01 that `submit_completion` itself was never exposed to (a non-member's Game lookup is already hidden by `games_select_team_member` RLS, so it never reaches the insert) but a direct REST insert was: an outsider could otherwise attach a Completion to any `active` Game id they could guess, corrupting exactly the "Team members can read all Completions ... to see each other's progress" guarantee this ticket depends on.
- Verified against a local Supabase instance with real signed-up Leader/Member/outsider users over HTTP: a full 3×3 playthrough (progressive score 1 → 2 → 6 → … → 38, matching 9 Cells + 8 Bingo lines × 3 + a 5-point Blackout) confirmed the score math and that `new_bingo_lines` reports only lines completed by *that* submission (e.g. the already-complete anti-diagonal correctly excluded from the final cell's diff); also confirmed the non-active rejection, the duplicate-completion rejection, two Members scoring independently on the same board, an outsider rejected both through `submit_completion` ("Game not found") and via direct REST (`403`), a Member blocked from inserting on another Member's behalf, Team-wide read access, outsider read rejection, and a past `completed_at` being accepted.

## Completion photo storage

Implemented in the `add_completion_photo_storage` migration (a private Storage bucket + RLS + one Postgres function) plus this project's first Edge Function, `list-completions`.

- The `completion-photos` bucket is private (`public = false`) with `file_size_limit = 10 MiB` and `allowed_mime_types = ['image/jpeg', 'image/png']` set directly on the bucket — the Storage service enforces both on every upload, so neither constraint needed any application code.
- There's no custom "request a signed upload URL" function: objects always live at `{member_id}/{completion_id}/photo`, a path the client can already compute itself (it has both from auth and from `submit_completion`, ticket 08), so it calls Storage's own `createSignedUploadUrl` directly. The `completion_photos_insert_own` storage RLS policy — own `member_id` prefix *and* that the `completion_id` segment names a Completion this Member actually owns, not just a plausible-looking path — is what "the backend validates the caller owns the Completion" actually reduces to here; same for `completion_photos_select_team_member`, gated through `completions` → `games` → `is_team_member` (ticket 01) rather than the path's own `member_id` segment, so any Team member can read any Completion's photo, not just their own.
- `set_completion_photo(_completion_id)` is the one piece Storage RLS can't do alone: it confirms a real uploaded object exists at the *exact* expected path (derived from `auth.uid()` + `_completion_id`, never a caller-supplied path — accepting an arbitrary path would let a Member link someone else's already-uploaded photo to their own Completion) before writing `completions.photo_url`, which is what keeps "`photo_url` is null until a photo is successfully uploaded" true by construction. It's `SECURITY DEFINER`: ticket 01 never gave `completions` an UPDATE policy at all (only INSERT/SELECT), so a `SECURITY INVOKER` UPDATE here would silently affect zero rows under RLS's default-deny — caught by testing this end-to-end (the function returned a success payload while the row stayed unchanged) before switching to DEFINER, which is safe only because the ownership check right above it already fully constrains the write before DEFINER's elevated privilege is used at all.
- `photo_url` stores the raw Storage path, not a URL (the column name predates this ticket) — the bucket is private, so per the ticket's own "Read access" section, a real usable URL is a signed one minted fresh on every read, which can't be done in SQL at all (no network call from Postgres). This is also why ticket 08's "List Completions for a Game" and "Get My Completions for a Game" — plain REST reads at the time, needing no new code — are superseded here by `list-completions`, an Edge Function covering both (plus looking up a single Completion, via an optional `completion_id`) that resolves each row's `photo_url` to a signed URL before returning it, rather than the raw path a plain REST read would have to return. It forwards the caller's own `Authorization` header to every Supabase client call it makes, so `completions_select_team_member` and `completion_photos_select_team_member` RLS are what actually enforce visibility — the function carries no authorization logic of its own to drift out of sync with those policies.
- `list-completions` is this app's first Edge Function, exactly the case ADR 0001 reserves `supabase/functions/` for ("anything that genuinely needs an external call or a non-SQL runtime") — signing a Storage URL is a real call to the Storage service's own signing endpoint, not expressible in SQL.
- A genuinely subtle SQL bug surfaced only by live testing, worth calling out: the `completion_photos_select_team_member` policy's `exists` subquery joins `games`, which has its own `name` column — an unqualified `name` inside `storage.foldername(name)` silently resolved to `games.name` instead of the outer `storage.objects.name`, with no ambiguity error, since Postgres prefers an inner FROM-clause column over a correlated outer reference. A bare `select * from storage.objects` returned zero rows for every user, including the object's own owner, until `objects.name` was qualified explicitly. Both this bucket's policies now qualify it, even in the INSERT policy where it isn't currently ambiguous, as a guard against the same mistake if that policy is ever extended to join another `name`-having table.
- Verified against a local Supabase instance (database, Storage, and the Edge Function together) with real signed-up Leader/Member/outsider users over HTTP: upload to one's own path, link via `set_completion_photo`, sign and fetch the photo as a teammate with the downloaded bytes matching the upload, a rejected upload to another Member's path, a rejected oversized (>10 MB) and wrong-mime-type (`text/plain`) upload, an outsider rejected on both the signed-URL request and a raw Storage read, and `photo_url` staying `null` until `set_completion_photo` actually confirmed the upload.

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
