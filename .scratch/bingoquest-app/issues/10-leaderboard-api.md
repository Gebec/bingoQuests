# 10: Leaderboard API

**What to build:** Any Team Member can fetch a ranked Leaderboard for a Game. Scores are derived from Completions using the domain logic module. An All Time view aggregates scores across all Games in the Team. This is a read-only API with no new writes.

**Blocked by:** 08, 03

**Status:** ready-for-agent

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

- [ ] Game Leaderboard returns all Team Members ranked by Points for the given Game
- [ ] A Member with zero Completions appears at the bottom of the Leaderboard (not missing)
- [ ] Score matches the output of `calculateScore` for the same inputs (cross-check with unit tests from ticket 03)
- [ ] Ties are broken by earliest last-Completion timestamp (earlier = higher rank)
- [ ] All Time Leaderboard correctly sums across multiple ended Games
- [ ] A user outside the Team cannot fetch the Leaderboard (RLS check)
- [ ] Response time is under 500 ms for a 5×5 Game with 10 Members
