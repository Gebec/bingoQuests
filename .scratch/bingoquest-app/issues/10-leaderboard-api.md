# 10: Leaderboard API

**What to build:** Any Team Member can fetch a ranked Leaderboard for a Game. Scores are derived from Completions using the domain logic module. An All Time view aggregates scores across all Games in the Team. This is a read-only API with no new writes.

**Blocked by:** 08, 03

**Status:** ready-for-agent (fully implemented and verified; kept at this label only because the tracker has no "complete" label — same gap noted in tickets 03/04/05)

## Operations

### Game Leaderboard
- Input: game id
- For each Member who has at least one Completion in the Game (plus Members with zero Completions, ranked last):
  - Fetch all their Completions (task positions + count)
  - Run `detectBingos(completedPositions, boardSize)` → BingoLines
  - Run `calculateScore(completedCellCount, bingoLines, boardSize)` → Points
- Return: ranked list of `{ rank, member: Profile, points, bingoCount, completedCellCount }`
- Sorted by points descending; ties broken by earliest last-Completion timestamp

### All Time Leaderboard
- Input: team id
- For each Member of the Team, sum their Points across all Games in the Team (including ended Games)
- Return: ranked list of `{ rank, member: Profile, totalPoints, gamesPlayed }`

### Performance note
- For v1, computing scores in-process (fetch completions, run domain logic) is acceptable
- If query times exceed 500 ms on a 5×5 board with 5 members, consider a Postgres function to do the aggregation closer to the data

## Acceptance criteria

- [x] Game Leaderboard returns all Team Members ranked by Points for the given Game
- [x] A Member with zero Completions appears at the bottom of the Leaderboard (not missing)
- [x] Score matches the output of `calculateScore` for the same inputs (cross-check with unit tests from ticket 03)
- [x] Ties are broken by earliest last-Completion timestamp (earlier = higher rank)
- [x] All Time Leaderboard correctly sums across multiple ended Games
- [x] A user outside the Team cannot fetch the Leaderboard (RLS check)
- [x] Response time is under 500 ms for a 5×5 Game with 10 Members

## Comments

- **Architecture, per ADR 0001**: both operations are Postgres functions (`game_leaderboard`, `all_time_leaderboard`), called via `supabase.rpc()`, in the `add_leaderboard_api` migration — not an Edge Function, since neither needs an external call or a non-SQL runtime. The ticket's own "fetch completions, run domain logic in-process" framing describes a client-side implementation strategy; this repo's established precedent (ADR 0001, tickets 04–09) is to push pure SQL/RLS-shaped reads like this one into the database instead, so that's what's built here, matching the ticket's own fallback ("if query times exceed 500ms ... consider a Postgres function").
- Neither re-implements `detectBingos`/`calculateScore` a third time: `game_leaderboard` calls `detect_member_bingo_lines` and `member_score` (ticket 08's `plpgsql` ports of those two domain functions) directly, once per Team Member, for an explicit `_member_id` rather than `auth.uid()` — exactly the reuse ticket 08's own migration comment anticipated this ticket would need. `all_time_leaderboard` likewise calls `member_score` per (Member, Game) pair and sums.
- **Zero-Completion Members aren't a special case**: both functions start from `team_memberships` and left-join Completions/scores, so every Team Member gets a row whether or not they've played — `game_leaderboard` lands them at the bottom purely because 0 points sorts last; `all_time_leaderboard` shows them at `0`/`0` rather than omitting them, for the same "For each Member of the Team" reasoning even though the ticket's acceptance criteria only state the zero-Completion requirement for the Game view.
- **Tie-break**: `game_leaderboard` orders by points descending, then earliest `last_completed_at` (a Member with no Completions has a null `last_completed_at`, sorted after every real timestamp) — per the ticket. This is unreachable in practice as an actual tie-breaker, since 0 Completions always means 0 points, which any Member with a real Completion already outranks on points alone; it's implemented anyway because the ticket states it as a rule, not an optimization. `all_time_leaderboard` has no specified tie-break; ties are broken on `member_id` only for deterministic ordering across repeated calls.
- **`games_played`** (All Time view) counts Games where that Member's summed score is `> 0`, not a second query against `completions` — a Completion always scores at least `+1`, so "scored" and "has ≥ 1 Completion" are the same condition for this purpose.
- **RLS, not an explicit check, enforces "outsider cannot fetch"**: both functions are `SECURITY INVOKER` + `stable`; the existing `games_select_team_member`/`teams_select` policies (member-only, tickets 01/04) hide the Game/Team from a non-member, so each function's own initial lookup fails with the same non-distinguishing "Game not found"/"Team not found" error `get_team_by_id`/`get_board` (tickets 04/06) already use for this — no new policy needed.
- **Verification method**: no Vitest suite for this ticket — same reasoning as tickets 04–09, the behavior under test (RLS enforcement, real cross-Game aggregation, timing) only exists against a live Postgres+PostgREST+GoTrue instance. Verified against a local Supabase instance (`supabase start`, Docker) with real signed-up Leader/Member/outsider users calling the RPCs over HTTP with their own JWTs: a 3×3 Game where one Member completes a full row (Bingo, 6 points), two Members tie at 1 point each with different `completed_at` timestamps (earlier ranks higher) and the Leader's own zero Completions lands last; a second, ended Game confirmed `all_time_leaderboard` sums correctly across both Games (8 total points / 2 games played for the Bingo-scoring Member, 0/0 for the Leader); an outsider rejected on both `game_leaderboard` and `all_time_leaderboard` (and on a nonexistent game id); `game_leaderboard` timed at ~20–37ms for a 5×5 Game with 14 Members (10 of them with real Completions), well inside the 500ms/10-Member budget. Local stack torn down after verification; no state persists outside the migration file.
- **Caught by `/review`, fixed**: `all_time_leaderboard`'s not-found check originally used `select exists(select 1 from teams where id = _team_id) into _team_exists`, a third not-found idiom alongside the two already established in this codebase (full-row `select ... into strict ... exception when no_data_found`, and `game_leaderboard`'s own single-column null-check two functions up in the same migration). Changed to match `game_leaderboard`'s idiom (`select id into _team_check from teams where id = _team_id; if _team_check is null then ...`) for internal consistency within one file. Behaviorally identical — re-verified after the change (valid Team still returns all 14 Members correctly ranked, nonexistent Team still raises "Team not found").
- Documented in `apps/api/README.md`'s new Leaderboard section.
- Not implemented: real-time Leaderboard push/subscriptions (spec explicitly allows polling in v1) and any client/UI rendering — out of scope for this backend ticket.
