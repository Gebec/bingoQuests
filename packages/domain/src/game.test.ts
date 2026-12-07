import { expect, it } from "vitest";
import {
  calculateScore,
  detectBingos,
  generateBoardLayout,
  getGameState,
  type Position,
} from "./game";

const pos = (row: number, col: number): Position => ({ row, col });

it("detects a completed row on a 3x3 Board", () => {
  const completed = [pos(0, 0), pos(0, 1), pos(0, 2)];

  expect(detectBingos(completed, "3x3")).toEqual([
    [pos(0, 0), pos(0, 1), pos(0, 2)],
  ]);
});

it("detects a completed column on a 4x4 Board", () => {
  const completed = [pos(0, 2), pos(1, 2), pos(2, 2), pos(3, 2)];

  expect(detectBingos(completed, "4x4")).toEqual([
    [pos(0, 2), pos(1, 2), pos(2, 2), pos(3, 2)],
  ]);
});

it("detects both diagonals on a 5x5 Board", () => {
  const mainDiagonal = [pos(0, 0), pos(1, 1), pos(2, 2), pos(3, 3), pos(4, 4)];
  const antiDiagonal = [pos(0, 4), pos(1, 3), pos(2, 2), pos(3, 1), pos(4, 0)];

  const bingos = detectBingos([...mainDiagonal, ...antiDiagonal], "5x5");

  expect(bingos).toHaveLength(2);
  expect(bingos).toContainEqual(mainDiagonal);
  expect(bingos).toContainEqual(antiDiagonal);
});

it("does not count a line that is one Cell short", () => {
  const completed = [pos(0, 0), pos(0, 1)];

  expect(detectBingos(completed, "3x3")).toEqual([]);
});

it("returns every line when several Bingos are complete at once", () => {
  const firstRow = [pos(0, 0), pos(0, 1), pos(0, 2)];
  const firstColumn = [pos(0, 0), pos(1, 0), pos(2, 0)];

  const bingos = detectBingos([...firstRow, ...firstColumn], "3x3");

  expect(bingos).toHaveLength(2);
  expect(bingos).toContainEqual(firstRow);
  expect(bingos).toContainEqual(firstColumn);
});

it("still returns a previously-detected Bingo line once more Cells are completed", () => {
  const firstRow = [pos(0, 0), pos(0, 1), pos(0, 2)];
  const firstColumn = [pos(0, 0), pos(1, 0), pos(2, 0)];

  const afterFirstRow = detectBingos(firstRow, "3x3");
  const afterBothLines = detectBingos([...firstRow, ...firstColumn], "3x3");

  expect(afterFirstRow).toEqual([firstRow]);
  expect(afterBothLines).toContainEqual(firstRow);
  expect(afterBothLines).toHaveLength(2);
});

it("scores one Point per completed Cell when no Bingo is complete", () => {
  expect(calculateScore(3, [], "3x3")).toBe(3);
});

it("adds a 3 Point bonus for a completed Bingo line", () => {
  const firstRow = [pos(0, 0), pos(0, 1), pos(0, 2)];

  expect(calculateScore(3, [firstRow], "3x3")).toBe(6);
});

it("adds a bonus for each of several completed Bingo lines", () => {
  const firstRow = [pos(0, 0), pos(0, 1), pos(0, 2)];
  const firstColumn = [pos(0, 0), pos(1, 0), pos(2, 0)];

  expect(calculateScore(6, [firstRow, firstColumn], "3x3")).toBe(12);
});

it("adds a 5 Point Blackout bonus when every Cell on a 3x3 Board is complete", () => {
  const allCells = Array.from({ length: 3 }, (_, row) =>
    Array.from({ length: 3 }, (_, col) => pos(row, col)),
  );
  const everyLine = detectBingos(allCells.flat(), "3x3");

  expect(everyLine).toHaveLength(8);
  expect(calculateScore(9, everyLine, "3x3")).toBe(9 + 8 * 3 + 5);
});

it.each([
  { boardSize: "4x4" as const, side: 4, lineCount: 10 },
  { boardSize: "5x5" as const, side: 5, lineCount: 12 },
])(
  "awards the Blackout bonus exactly once on a $boardSize Board",
  ({ boardSize, side, lineCount }) => {
    const cellCount = side * side;
    const allCells = Array.from({ length: side }, (_, row) =>
      Array.from({ length: side }, (_, col) => pos(row, col)),
    ).flat();
    const everyLine = detectBingos(allCells, boardSize);

    expect(everyLine).toHaveLength(lineCount);
    expect(calculateScore(cellCount, everyLine, boardSize)).toBe(
      cellCount + lineCount * 3 + 5,
    );
  },
);

it.each([
  { boardSize: "3x3" as const, taskCount: 9 },
  { boardSize: "4x4" as const, taskCount: 16 },
  { boardSize: "5x5" as const, taskCount: 25 },
])(
  "returns one position per Task for a $boardSize Board",
  ({ boardSize, taskCount }) => {
    expect(generateBoardLayout(taskCount, boardSize)).toHaveLength(taskCount);
  },
);

it("returns fewer positions than Cells when the Leader adds fewer Tasks than the Board holds", () => {
  const layout = generateBoardLayout(5, "4x4");
  const keys = layout.map(({ row, col }) => `${row},${col}`);
  const everyCellKey = Array.from({ length: 4 }, (_, row) =>
    Array.from({ length: 4 }, (_, col) => `${row},${col}`),
  ).flat();

  expect(layout).toHaveLength(5);
  expect(new Set(keys).size).toBe(5);
  for (const key of keys) expect(everyCellKey).toContain(key);
});

it.each([
  { boardSize: "3x3" as const, side: 3 },
  { boardSize: "4x4" as const, side: 4 },
  { boardSize: "5x5" as const, side: 5 },
])(
  "covers every Cell of a $boardSize Board exactly once, with no duplicates",
  ({ boardSize, side }) => {
    const layout = generateBoardLayout(side * side, boardSize);
    const keys = layout.map(({ row, col }) => `${row},${col}`);

    expect(new Set(keys).size).toBe(side * side);
    expect([...keys].sort()).toEqual(
      Array.from({ length: side }, (_, row) =>
        Array.from({ length: side }, (_, col) => `${row},${col}`),
      )
        .flat()
        .sort(),
    );
  },
);

it.each([
  { boardSize: "3x3" as const, side: 3 },
  { boardSize: "4x4" as const, side: 4 },
  { boardSize: "5x5" as const, side: 5 },
])(
  "keeps every position within the bounds of a $boardSize Board",
  ({ boardSize, side }) => {
    const layout = generateBoardLayout(side * side, boardSize);

    for (const { row, col } of layout) {
      expect(row).toBeGreaterThanOrEqual(0);
      expect(row).toBeLessThan(side);
      expect(col).toBeGreaterThanOrEqual(0);
      expect(col).toBeLessThan(side);
    }
  },
);

const seededRandom = (seed: number) => () => {
  seed = (seed * 1664525 + 1013904223) % 2 ** 32;
  return seed / 2 ** 32;
};

it("returns the same layout for two calls with the same seed", () => {
  const first = generateBoardLayout(25, "5x5", seededRandom(42));
  const second = generateBoardLayout(25, "5x5", seededRandom(42));

  expect(first).toEqual(second);
});

it("shuffles the Cells rather than returning them in Board order", () => {
  const layout = generateBoardLayout(9, "3x3", seededRandom(7));
  const boardOrder = [
    pos(0, 0), pos(0, 1), pos(0, 2),
    pos(1, 0), pos(1, 1), pos(1, 2),
    pos(2, 0), pos(2, 1), pos(2, 2),
  ];

  expect(layout).not.toEqual(boardOrder);
});

it("rejects a Task count that will not fit on the Board", () => {
  expect(() => generateBoardLayout(26, "5x5")).toThrow(
    "Cannot place 26 Tasks on a 5x5 Board (25 Cells)",
  );
});

const schedule = {
  startDate: new Date("2026-03-01T00:00:00Z"),
  endDate: new Date("2026-03-31T00:00:00Z"),
};

it("reports a Game whose Board has not been generated as draft", () => {
  const now = new Date("2026-02-01T00:00:00Z");

  expect(getGameState({ ...schedule, boardGenerated: false }, now)).toBe(
    "draft",
  );
});

it("reports a Game with a generated Board before its start date as ready", () => {
  const now = new Date("2026-02-28T23:59:59Z");

  expect(getGameState({ ...schedule, boardGenerated: true }, now)).toBe(
    "ready",
  );
});

it("reports a Game between its start date (inclusive) and end date (exclusive) as active", () => {
  const now = new Date("2026-03-15T12:00:00Z");

  expect(getGameState({ ...schedule, boardGenerated: true }, now)).toBe(
    "active",
  );
});

it("reports a Game at or after its end date as ended", () => {
  const now = new Date("2026-04-01T00:00:00Z");

  expect(getGameState({ ...schedule, boardGenerated: true }, now)).toBe(
    "ended",
  );
});

it("treats the exact start date as active", () => {
  expect(
    getGameState({ ...schedule, boardGenerated: true }, schedule.startDate),
  ).toBe("active");
});

it("treats the exact end date as ended", () => {
  expect(
    getGameState({ ...schedule, boardGenerated: true }, schedule.endDate),
  ).toBe("ended");
});
