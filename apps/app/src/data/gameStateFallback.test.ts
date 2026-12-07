import { expect, it, vi } from "vitest";

import { loadGameWithFreshState, type GameRow } from "./gameStateFallback";

const game = (overrides: Partial<GameRow> = {}): GameRow => ({
  startDate: new Date("2026-01-01T00:00:00Z"),
  endDate: new Date("2026-01-08T00:00:00Z"),
  boardGenerated: true,
  state: "active",
  ...overrides,
});

const now = () => new Date("2026-01-03T00:00:00Z");

it("returns the fetched Game without re-fetching when local and server state agree", async () => {
  const fetchGame = vi.fn().mockResolvedValue(game({ state: "active" }));

  const result = await loadGameWithFreshState(fetchGame, now);

  expect(result.state).toBe("active");
  expect(fetchGame).toHaveBeenCalledTimes(1);
});

it("re-fetches exactly once when local state disagrees with the stale server state", async () => {
  const fetchGame = vi
    .fn()
    .mockResolvedValueOnce(game({ state: "ready" }))
    .mockResolvedValueOnce(game({ state: "active" }));

  const result = await loadGameWithFreshState(fetchGame, now);

  expect(result.state).toBe("active");
  expect(fetchGame).toHaveBeenCalledTimes(2);
});

it("never loops: a second re-fetch that still disagrees is returned as-is", async () => {
  const fetchGame = vi.fn().mockResolvedValue(game({ state: "ready" }));

  const result = await loadGameWithFreshState(fetchGame, now);

  expect(result.state).toBe("ready");
  expect(fetchGame).toHaveBeenCalledTimes(2);
});
