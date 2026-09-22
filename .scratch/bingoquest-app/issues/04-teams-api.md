# 04: Teams — create, invite code, join, list

**What to build:** A signed-in user can create a Team (becoming its Leader), share an Invite Code, and join a Team via that code. A user's list of Teams is queryable with member count and active Game status per Team.

**Blocked by:** 01, 02

**Status:** ready-for-agent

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

- [ ] Creating a Team produces a unique Invite Code every time
- [ ] Two users joining by the same code both appear in `team_memberships`
- [ ] Joining a Team you are already a member of returns the team without creating a duplicate membership
- [ ] Listing Teams returns correct member count for each
- [ ] A user cannot read a Team they are not a member of (RLS check)
- [ ] An invalid invite code returns a clear error (not a 500)
