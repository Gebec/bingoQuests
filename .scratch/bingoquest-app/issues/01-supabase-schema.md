# 01: Supabase project + database schema + RLS

**What to build:** Create the Supabase project and establish the full database schema that every other backend ticket builds on. By the end of this ticket, a developer can connect to the database, inspect all tables, and verify that row-level security prevents cross-user data leakage.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

## Tables to create

- `profiles` — one row per authenticated user (id refs `auth.users`, display name, avatar URL)
- `teams` — id, name, invite code (unique, short alphanumeric e.g. `BQST-4X7K`), leader id (refs `profiles`), created at
- `team_memberships` — team id, member id (refs `profiles`), joined at; composite PK
- `games` — id, team id, name, board size (enum: `3x3` | `4x4` | `5x5`), start date, end date, board visible before start (bool), state (enum: `draft` | `ready` | `active` | `ended`), created at
- `tasks` — id, game id, text, board row (nullable int), board col (nullable int); row/col are null until the Leader launches
- `completions` — id, game id, task id, member id, completed at (user-supplied date), note text (nullable), photo url (nullable); unique constraint on (task\_id, member\_id)
- `push_tokens` — id, member id (refs `profiles`), expo push token, created at; unique constraint on (member\_id, expo\_push\_token)
- `predefined_tasks` — id, text, category (nullable); seeded with a starter library of ~50 tasks across categories (sport, travel, reading, food, social, creative)

## RLS policies (intent, not exact SQL)

- `profiles`: users can read any profile; can only update their own
- `teams`: members of the team can read; leader can update; anyone can read a team by invite code (for the join flow)
- `team_memberships`: members of the team can read all rows for their team; a user can insert their own membership (join); no deletes in v1
- `games`: team members can read; leader can insert and update (while in draft)
- `tasks`: team members can read; leader can insert/update/delete while game is in draft
- `completions`: team members can read all completions for their game; each member can insert their own completion only; no updates or deletes
- `push_tokens`: each user can read/insert/delete only their own tokens
- `predefined_tasks`: all authenticated users can read; no writes from clients

## Acceptance criteria

- [x] All tables exist with correct columns, types, and constraints
- [x] Unique constraint on `teams.invite_code` is in place
- [x] Unique constraint on `completions(task_id, member_id)` is in place
- [x] RLS is enabled on every table
- [x] A user querying `games` cannot see games from teams they are not a member of
- [x] `predefined_tasks` is seeded with at least 30 tasks across at least 4 categories
- [x] Schema is captured in a migration file (Supabase CLI `supabase/migrations/`)

## Comments

- Implemented as `apps/api/supabase/migrations/20260922140205_init_schema.sql` (created via `supabase init` + `supabase migration new`). All 8 tables, both enums (`board_size`, `game_state`), and RLS policies per the intent above are in place. Two `SECURITY DEFINER` helper functions (`is_team_member`, `is_team_leader`) avoid RLS self-recursion on the team tables. Seeded 50 predefined tasks across 6 categories (sport, travel, reading, food, social, creative).
- Verified end-to-end against a local Supabase/Postgres instance (`supabase start`, Docker): migration applies cleanly, RLS is enabled on every table, and cross-team isolation was confirmed live — a non-member sees 0 games for another team's game, the team's own member/leader sees it, self-service membership inserts (join via invite code) succeed, and inserting a membership row on someone else's behalf is rejected by RLS. Local stack was torn down after verification (`supabase stop`); no state persists outside the migration file.
- Note: `apps/api/supabase/config.toml` bumps the local Inbucket/Mailpit dev port from the CLI default `54324` to `54334` — `54324` collided with macOS's `rapportd` on this machine. Cosmetic, local-dev-only.
- Live Supabase project created (ref `vznugadugvsypkyvndnw`), linked via `supabase link`, and the migration pushed with `supabase db push`. Re-ran the same verification queries against the live project: all 8 tables present with RLS enabled, `predefined_tasks` has 50 rows across 6 categories, `supabase migration list` shows local/remote in sync.
- Still open for ticket 02: the `auth.users` insert trigger that auto-populates `profiles` (out of scope here per the ticket split).
- **Superseded by ticket 04**: the `teams_select` RLS policy below (`using (true)`, any authenticated user can read any Team) was tightened to members-only in `apps/api/supabase/migrations/20261130144605_add_teams_operations.sql`, once the invite-code lookup it existed to support moved into a `SECURITY DEFINER` function. Also, `teams.invite_code`'s plain `unique` constraint (acceptance criterion above) was replaced by a case-insensitive unique index in that same migration. Both changes are new migrations, not edits to this one.
- **Superseded by ticket 05**: `games_insert_leader`'s `with check` only verified leadership, never constraining `state` — a Leader's direct insert could set any state; `draft` only held by virtue of the column default, not enforcement. Tightened in `apps/api/supabase/migrations/20261130151155_add_game_task_operations.sql` to `with check (is_team_leader(team_id, auth.uid()) and state = 'draft')`.
