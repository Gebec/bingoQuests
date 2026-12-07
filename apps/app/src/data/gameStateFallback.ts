import { getGameState, type GameState } from "@bingoquests/domain";

export type GameRow = {
  startDate: Date;
  endDate: Date;
  boardGenerated: boolean;
  state: GameState;
};

// The server's `games.state` lags real time by up to 5 minutes between
// pg_cron runs (ticket 07). On load, compare it against the locally derived
// state; a mismatch means the row is stale, so re-fetch once to pick up the
// authoritative value. A second mismatch after that re-fetch is left alone -
// it means the server genuinely hasn't caught up yet, not a bug to retry
// away, so this never loops.
export async function loadGameWithFreshState<T extends GameRow>(
  fetchGame: () => Promise<T>,
  now: () => Date = () => new Date(),
): Promise<T> {
  const game = await fetchGame();
  const localState = getGameState(game, now());

  if (localState === game.state) {
    return game;
  }

  return fetchGame();
}
