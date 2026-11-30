# 03: Game Domain Logic module + full test suite

**What to build:** A pure-function module containing all game rule logic — board generation, bingo detection, score calculation, and game state derivation. No database, no network, no React Native. This module is the single source of truth for scoring and will be called by both the client and server-side functions.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent (fully implemented and verified — kept at this label only because the tracker has no "complete" label; see Comments)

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
- [x] Detects a completed first row on a 3×3 board
- [x] Detects a completed column on a 4×4 board
- [x] Detects both diagonals on a 5×5 board
- [x] Returns empty array for a partial line (one cell missing)
- [x] Returns all lines when multiple bingos exist simultaneously
- [x] (from `spec.md`, not this ticket's own list) A previously-detected Bingo line is still returned once more Cells are completed

**`calculateScore`**
- [x] 3 completed cells, no bingos → 3 pts
- [x] 3 completed cells + 1 bingo → 6 pts (3 + 3 bonus)
- [x] 2 bingos, 6 cells → 12 pts (6 + 3 + 3)
- [x] All cells complete on 3×3 (blackout) → 9 + (8 lines × 3) + 5 = 38 pts
- [x] Blackout bonus is awarded exactly once regardless of board size

**`generateBoardLayout`**
- [x] Returns exactly `taskCount` positions for each board size — tested for `taskCount === cellCount` *and* `taskCount < cellCount` (the latter is the only path that exercises the `.slice()` truncation)
- [x] No duplicate positions in the output
- [x] All positions are within the grid bounds — tested for all three board sizes
- [x] Two calls with the same seed return the same layout (if seeded random is used)

**`getGameState`**
- [x] Returns `draft` when start date is in the future (game has no start date set — treat as draft) — *reinterpreted, see Comments: returns `draft` when the Board has not been generated*
- [x] Returns `ready` when now is before the start date
- [x] Returns `active` when now is between start and end date (inclusive) — *reinterpreted, see Comments: end date is exclusive, per the explicit boundary case below*
- [x] Returns `ended` when now is after the end date
- [x] Handles boundary: now === startDate → `active`
- [x] Handles boundary: now === endDate → `ended`

## Acceptance criteria

- [x] All functions are exported from a single module with no side effects
- [x] All test cases above pass
- [x] Test coverage for the module is 100% branch coverage

## Comments

- Implemented as `apps/api/src/domain/game.ts` with its suite in `apps/api/src/domain/game.test.ts` — 31 tests, built test-first (one RED→GREEN cycle per behaviour). All four functions are pure, with no imports and no module-level side effects.
- Coverage is enforced, not just measured: `apps/api/vitest.config.ts` pins 100% thresholds for branches, functions, lines and statements over `src/`, so `npm run test:coverage` fails if it regresses. Current run: 100% on all four (11/11 branches, 46/46 statements).
- **Test infrastructure set up in this ticket** (the repo had none): TypeScript + Vitest, `tsconfig.json` (strict), `vitest.config.ts`, and `typecheck`/`test`/`test:watch`/`test:coverage` scripts in `apps/api/package.json`. Vitest was chosen over Node's built-in runner for its enforceable coverage thresholds — confirmed with the user, and this sets the precedent for the repo.
- **Spec contradiction resolved (`getGameState`)**: the ticket asked for both "returns `draft` when start date is in the future" and "returns `ready` when now is before the start date" — the same condition with two different answers. `CONTEXT.md` defines Draft as "Leader is adding Tasks. Board not yet generated", which is not a date-derived state at all, and `games.start_date` is `NOT NULL`, so a persisted Draft Game always has dates. Settled with the user: the function takes `boardGenerated: boolean` alongside the dates (derivable from whether Tasks have board positions assigned), and returns `draft` when it is false. The parameter name was initially `launched`, which doesn't appear anywhere in `CONTEXT.md` and collided with two other existing phrasings ("board generated" for the Ready transition, "Leader publishes the Board" for the notification) — renamed to `boardGenerated` to match `CONTEXT.md`'s own wording for this exact transition. The ticket's `draft` test case is checked off against the reinterpretation, not its literal wording.
- Boundary semantics, since the ticket's wording was also loose here ("between start and end date (inclusive)" vs. "now === endDate → `ended`"): the explicit boundary cases win — start date **inclusive**, end date **exclusive**. `CONTEXT.md`'s Game States section said "Active — Between start date and end date" / "Ended — End date has passed", which doesn't commit to a boundary either way; tightened it in this ticket to state the inclusive/exclusive split explicitly, so the domain doc and the implementation agree.
- Two interface additions beyond the ticket's prototype signatures, both for testability/safety: `generateBoardLayout` takes an optional `random` function (defaults to `Math.random`) so a seeded generator can be injected — this is what makes the "same seed → same layout" case testable — and it throws if `taskCount` exceeds the Board's Cell count rather than silently dropping Tasks. Positions are zero-indexed.
- **Gaps caught by review, fixed**: the original test list only exercised `generateBoardLayout` at `taskCount === cellCount`, so the `.slice(0, taskCount)` truncation path (the realistic case — a Leader rarely fills every Cell) had no test; added one at `taskCount < cellCount`. The grid-bounds test only covered 4×4; parameterized across all three sizes. `spec.md`'s broader test list (distinct from this ticket's own, narrower list) also asked that a Bingo detected in an earlier call still be returned once more Cells complete — added, since `detectBingos` is pure and stateless, nothing in the implementation changed.
- **Noted, not changed**: `calculateScore` trusts the caller's `completedCellCount` for the blackout check rather than cross-referencing `bingoLines` — a caller passing a wrong count would silently get a wrong score. `detectBingos` similarly ignores out-of-grid positions rather than rejecting them, while `generateBoardLayout` throws on an invalid `taskCount`. This asymmetry is deliberate, not an oversight: all four functions are internal, server/client-trusted call sites (no untrusted/boundary input reaches them directly), and the one guard that exists (`generateBoardLayout`'s overflow check) protects against silent *data loss* (Tasks dropped off the Board), which is categorically different from a caller-side bug in how it counts its own already-validated data. Flagging this now so ticket 06 (board launch) and 08 (completions) know not to assume these functions will catch a caller's own counting mistakes.
- **Tracker gap, flagged rather than papered over**: once implementation is genuinely finished with nothing left for either an agent or a human, none of the five canonical labels in `docs/agents/triage-labels.md` (needs-triage / needs-info / ready-for-agent / ready-for-human / wontfix) actually mean "done" — ticket 01 hit the same gap and was left at `ready-for-agent` despite being fully verified. This ticket follows that precedent (see Status line above) rather than inventing a new label unilaterally; worth deciding on a real "done" convention if the tracker is going to keep being used this way.
- Both the `boardGenerated` parameter and the inclusive/exclusive boundary are documented in `apps/api/README.md#testing` for whoever writes tickets 06 (board launch) and 10 (leaderboard) against this module. Note also that `getGameState` is a pure function derived from dates/flags, while `games.state` is a persisted column (`NOT NULL default 'draft'`) — two sources of truth that ticket 07 (state transitions) will need to reconcile (e.g. decide whether a scheduled job writes `getGameState`'s output into `games.state`, or `games.state` is authoritative and this function is client-side-only prediction).
