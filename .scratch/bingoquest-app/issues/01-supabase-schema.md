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

- [ ] All tables exist with correct columns, types, and constraints
- [ ] Unique constraint on `teams.invite_code` is in place
- [ ] Unique constraint on `completions(task_id, member_id)` is in place
- [ ] RLS is enabled on every table
- [ ] A user querying `games` cannot see games from teams they are not a member of
- [ ] `predefined_tasks` is seeded with at least 30 tasks across at least 4 categories
- [ ] Schema is captured in a migration file (Supabase CLI `supabase/migrations/`)
