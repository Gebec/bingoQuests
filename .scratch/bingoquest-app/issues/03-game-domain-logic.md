# 03: Game Domain Logic module + full test suite

**What to build:** A pure-function module containing all game rule logic — board generation, bingo detection, score calculation, and game state derivation. No database, no network, no React Native. This module is the single source of truth for scoring and will be called by both the client and server-side functions.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

## Functions to implement

```ts
// From spec — prototype-level signatures, not final
type BoardSize = '3x3' | '4x4' | '5x5'
type Position = { row: number; col: number }
type BingoLine = Position[]
type GameState = 'draft' | 'ready' | 'active' | 'ended'

// Returns a shuffled array of all (row, col) positions for the given board size
generateBoardLayout(taskCount: number, boardSize: BoardSize): Position[]

// Returns all fully completed lines (rows, columns, diagonals)
detectBingos(completedPositions: Position[], boardSize: BoardSize): BingoLine[]

// Applies scoring rules: +1/cell, +3/line bonus, +5 blackout bonus
calculateScore(completedCellCount: number, bingoLines: BingoLine[], boardSize: BoardSize): number

// Derives game state from dates — no DB call
getGameState(game: { startDate: Date; endDate: Date }, now: Date): GameState
```

## Scoring rules (from spec)

- Complete a Cell: +1 Point
- Complete a row, column, or diagonal (Bingo): +3 bonus Points
- Complete every Cell on the Board (Blackout): +5 bonus Points (once, on top of all line bonuses)

## Test cases required

**`detectBingos`**
- [ ] Detects a completed first row on a 3×3 board
- [ ] Detects a completed column on a 4×4 board
- [ ] Detects both diagonals on a 5×5 board
- [ ] Returns empty array for a partial line (one cell missing)
- [ ] Returns all lines when multiple bingos exist simultaneously

**`calculateScore`**
- [ ] 3 completed cells, no bingos → 3 pts
- [ ] 3 completed cells + 1 bingo → 6 pts (3 + 3 bonus)
- [ ] 2 bingos, 6 cells → 12 pts (6 + 3 + 3)
- [ ] All cells complete on 3×3 (blackout) → 9 + (8 lines × 3) + 5 = 38 pts
- [ ] Blackout bonus is awarded exactly once regardless of board size

**`generateBoardLayout`**
- [ ] Returns exactly `taskCount` positions for each board size
- [ ] No duplicate positions in the output
- [ ] All positions are within the grid bounds
- [ ] Two calls with the same seed return the same layout (if seeded random is used)

**`getGameState`**
- [ ] Returns `draft` when start date is in the future (game has no start date set — treat as draft)
- [ ] Returns `ready` when now is before the start date
- [ ] Returns `active` when now is between start and end date (inclusive)
- [ ] Returns `ended` when now is after the end date
- [ ] Handles boundary: now === startDate → `active`
- [ ] Handles boundary: now === endDate → `ended`

## Acceptance criteria

- [ ] All functions are exported from a single module with no side effects
- [ ] All test cases above pass
- [ ] Test coverage for the module is 100% branch coverage
