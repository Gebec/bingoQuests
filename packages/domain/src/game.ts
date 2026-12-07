export type BoardSize = "3x3" | "4x4" | "5x5";
export type Position = { row: number; col: number };
export type BingoLine = Position[];
export type GameState = "draft" | "ready" | "active" | "ended";

const SIDE_LENGTHS: Record<BoardSize, number> = {
  "3x3": 3,
  "4x4": 4,
  "5x5": 5,
};

const POINTS_PER_CELL = 1;
const BINGO_LINE_BONUS = 3;
const BLACKOUT_BONUS = 5;

export function generateBoardLayout(
  taskCount: number,
  boardSize: BoardSize,
  random: () => number = Math.random,
): Position[] {
  const side = SIDE_LENGTHS[boardSize];
  const cellCount = side * side;

  if (taskCount > cellCount) {
    throw new Error(
      `Cannot place ${taskCount} Tasks on a ${boardSize} Board (${cellCount} Cells)`,
    );
  }

  const positions: Position[] = [];
  for (let row = 0; row < side; row++) {
    for (let col = 0; col < side; col++) {
      positions.push({ row, col });
    }
  }

  for (let i = positions.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [positions[i], positions[j]] = [positions[j], positions[i]];
  }

  return positions.slice(0, taskCount);
}

const positionKey = ({ row, col }: Position): string => `${row},${col}`;

const boardLines = (boardSize: BoardSize): BingoLine[] => {
  const side = SIDE_LENGTHS[boardSize];
  const span = Array.from({ length: side }, (_, i) => i);

  return [
    ...span.map((row) => span.map((col) => ({ row, col }))),
    ...span.map((col) => span.map((row) => ({ row, col }))),
    span.map((i) => ({ row: i, col: i })),
    span.map((i) => ({ row: i, col: side - 1 - i })),
  ];
};

// Pure and stateless: given the same completedPositions, always returns the same
// lines, so a line detected in an earlier call still comes back once the Member
// completes more Cells (see "returns a previously-detected Bingo line again"
// below) - there is no notion of "newly" vs "already" detected inside this module.
export function detectBingos(
  completedPositions: Position[],
  boardSize: BoardSize,
): BingoLine[] {
  const completed = new Set(completedPositions.map(positionKey));

  return boardLines(boardSize).filter((line) =>
    line.every((position) => completed.has(positionKey(position))),
  );
}

export function calculateScore(
  completedCellCount: number,
  bingoLines: BingoLine[],
  boardSize: BoardSize,
): number {
  const side = SIDE_LENGTHS[boardSize];
  const isBlackout = completedCellCount === side * side;

  return (
    completedCellCount * POINTS_PER_CELL +
    bingoLines.length * BINGO_LINE_BONUS +
    (isBlackout ? BLACKOUT_BONUS : 0)
  );
}

// Draft is not derivable from dates (a Draft Game still has a start date), so the
// caller passes whether the Board has been generated. Start date is inclusive,
// end date exclusive: a Game is active from its start date until its end date.
export function getGameState(
  game: { startDate: Date; endDate: Date; boardGenerated: boolean },
  now: Date,
): GameState {
  if (!game.boardGenerated) return "draft";
  if (now < game.startDate) return "ready";
  if (now < game.endDate) return "active";

  return "ended";
}
