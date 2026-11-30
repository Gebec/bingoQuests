# 04: Teams — create, invite code, join, list

**What to build:** A signed-in user can create a Team (becoming its Leader), share an Invite Code, and join a Team via that code. A user's list of Teams is queryable with member count and active Game status per Team.

**Blocked by:** 01, 02

**Status:** ready-for-agent (fully implemented and verified; kept at this label only because the tracker has no "complete" label — same gap noted in ticket 03)

## Operations

### Create Team
- Insert a `teams` row with a generated unique Invite Code and the current user as leader
- Insert a `team_memberships` row for the leader
- Invite Code format: 4 uppercase alpha chars + `-` + 4 uppercase alpha chars (e.g. `BQST-4X7K`); regenerate on collision

### Join Team by Invite Code
- Look up `teams` by invite code (case-insensitive)
- If the user is already a member, return the team without error (idempotent)
- Insert a `team_memberships` row for the joining user
- Return the full team record

### List My Teams
- Return all Teams the current user is a member of
- Each Team includes: name, invite code, leader id, member count, and whether there is a Game in `active` or `ready` state

### Get Team by ID
- Return Team + members list (profiles) + current active Game summary (if any)
- Only accessible to members of the Team (enforced by RLS)

## Acceptance criteria

- [x] Creating a Team produces a unique Invite Code every time
- [x] Two users joining by the same code both appear in `team_memberships`
- [x] Joining a Team you are already a member of returns the team without creating a duplicate membership
- [x] Listing Teams returns correct member count for each
- [x] A user cannot read a Team they are not a member of (RLS check)
- [x] An invalid invite code returns a clear error (not a 500)

## Comments

- **Architecture decided with the user before implementation**: these operations are Postgres functions (RPC via `supabase.rpc()`), not Supabase Edge Functions. `apps/api/README.md` names Edge Functions as the architecture, but nothing in the repo had built one yet (`supabase/functions/` was empty), and `spec.md` explicitly deferred integration tests until "the backend choice is confirmed" — this was that confirmation. RPC was chosen because every one of these operations is pure SQL/RLS with no need for an external call or a non-SQL runtime; introducing Deno + its own test strategy for this ticket would have been new infra nothing here actually needs yet. Documented in `apps/api/README.md#teams`, which now also clarifies `supabase/functions/` stays reserved for operations that genuinely need it.
- Implemented as `apps/api/supabase/migrations/20261130144605_add_teams_operations.sql`: `generate_invite_code()` (private helper), `create_team`, `join_team_by_invite_code`, `list_my_teams`, `get_team_by_id`.
- **Invite code format**: the ticket's own prose ("4 uppercase alpha chars") contradicts both its own example (`BQST-4X7K`, which has digits) and `CONTEXT.md`'s glossary ("a short alphanumeric code"). Resolved in favor of alphanumeric, matching the example and the glossary (the authoritative source per `docs/agents/domain.md`).
- **RLS tightened**: `teams_select` (from ticket 01's migration) allowed any authenticated user to read any Team, justified at the time by the invite-code join flow needing to look up a Team before the reader was a member. That lookup now happens inside `join_team_by_invite_code`, which is `SECURITY DEFINER` and so doesn't depend on `teams_select` — freeing the policy to require membership, which is what this ticket's "Get Team by ID ... (enforced by RLS)" actually needs. This is a new migration altering the policy, not an edit to the already-applied/pushed migration from ticket 01.
- **A real bug was caught by integration testing, not by inspection**: with `teams_select` tightened, `create_team`'s `insert ... returning *` started failing RLS — Postgres filters an `INSERT`'s `RETURNING` output through the table's SELECT policy, and at the exact moment the team row is inserted, the leader isn't a Team member yet (that membership insert is the next statement). Fixed by making `create_team` `SECURITY DEFINER` too, for the same reason `join_team_by_invite_code` already was: both only ever write rows scoped to `auth.uid()`, so bypassing RLS doesn't let a caller act as anyone else. `list_my_teams` and `get_team_by_id` stay plain `SECURITY INVOKER`, so RLS is what actually enforces "members only" for reads.
- **A second gap caught by the spec review, fixed**: `join_team_by_invite_code`'s lookup is case-insensitive (`upper(invite_code) = upper(_invite_code)`), but ticket 01's original `unique` constraint on `invite_code` was case-*sensitive* — so a future duplicate differing only by case could make the lookup's `select into strict` throw an unhandled "too many rows" instead of the clean error this ticket's acceptance criteria require. Unreachable today (`generate_invite_code` only emits uppercase), but the lookup explicitly supports case-insensitive input, so the constraint should actually guarantee that. Fixed by replacing the plain unique constraint with a unique index on `upper(invite_code)`, closing the gap at the root rather than catching the symptom — see the note added to ticket 01's own Comments.
- **Verification method**: no Vitest suite for this ticket — the behavior under test (RLS enforcement, a real unique-constraint collision and retry) only exists against a live Postgres+PostgREST+GoTrue instance, so it was verified the same way tickets 01/02 were: `supabase db reset` + `supabase start` locally (Docker), then real signed-up users calling the RPCs over HTTP with their own JWTs (never as the Postgres superuser, which would bypass RLS and prove nothing). Specifically verified: two Teams created by the same leader get distinct invite codes; a forced permanent collision (mocking `generate_invite_code`) is retried 10 times and then raises a clear error rather than looping forever; a forced single collision is retried once and succeeds; a second user joining by a lowercased invite code succeeds (case-insensitivity); re-joining a Team is idempotent (confirmed via a direct row count — the composite PK + `ON CONFLICT DO NOTHING` prevents a duplicate); joining with a nonexistent code returns a `P0001` → HTTP 400 with a clear message, not a 500; `list_my_teams` returns the right `member_count` and Team set per user; `get_team_by_id` succeeds with full members list for the leader and is denied (same "Team not found" message as a nonexistent id, deliberately not distinguishing the two) for a non-member; a lowercase-duplicate invite code insert is now rejected by the new case-insensitive unique index. Local stack torn down after verification; no state persists outside the migration file.
- The Edge-Functions-vs-RPC decision is recorded as this repo's first ADR: [`docs/adr/0001-teams-operations-as-postgres-rpc.md`](../../../docs/adr/0001-teams-operations-as-postgres-rpc.md).
- Not implemented: Edge Functions, QR codes (frontend-only per the spec), and anything Game/Task-related — out of scope for this ticket.
