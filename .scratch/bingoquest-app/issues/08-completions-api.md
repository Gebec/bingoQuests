# 08: Completions API

**What to build:** A Member can submit a Completion for a Cell — self-reporting that they have finished a Task. The response includes the Member's updated score and any newly achieved Bingos. Team members can read all Completions for a Game to see each other's progress.

**Blocked by:** 07

**Status:** ready-for-agent

## Operations

### Submit Completion
- Insert a `completions` row: game id, task id, member id (from auth), completed\_at (user-supplied date, defaults to now), optional note text, optional photo URL (populated later by ticket 09 — accept null for now)
- Enforce: Game must be `active` (RLS / trigger from ticket 07)
- Enforce: unique (task\_id, member\_id) — return a clear error if the Member has already completed this Cell
- After insert, compute newly achieved Bingos:
  - Fetch all of the Member's Completions for the Game
  - Run `detectBingos` from the domain logic module
  - Diff against previously known Bingos to identify the newly completed lines
- Return: the new Completion record + updated score + list of newly achieved BingoLines (may be empty)

### List Completions for a Game
- Return all Completions for a given Game, grouped by member
- Each Completion includes: task id, member id, completed\_at, note, photo URL
- Accessible to all Members of the Team

### Get My Completions for a Game
- Return only the authenticated Member's Completions for a given Game
- Used by the client to render the Board (which cells are amber)

## Scoring note

Score is computed on read (not stored) by running `calculateScore` from the domain logic module over the Member's Completions. Do not store scores as a column — derive them. The Leaderboard ticket (10) will do this at scale.

## Acceptance criteria

- [ ] A Member can submit a Completion for an active Game
- [ ] Submitting a Completion for a cell already completed by that Member returns a clear error
- [ ] Submitting a Completion for a non-active Game returns a clear error
- [ ] The response includes newly achieved BingoLines (empty array if none)
- [ ] A Member cannot submit a Completion on behalf of another Member (RLS check)
- [ ] All Members of the Team can read Completions for a shared Game
- [ ] A user outside the Team cannot read Completions (RLS check)
- [ ] `completed_at` accepts a past date (for offline scenarios)
