# 07: Game state transitions (Ready → Active → Ended)

**What to build:** Games automatically advance through states when their start and end dates are crossed. `ready` → `active` when the start date arrives; `active` → `ended` when the end date passes. This is driven by a Supabase `pg_cron` scheduled job rather than client-side logic, so state is always authoritative in the database.

**Blocked by:** 06

**Status:** ready-for-agent

## Implementation

### pg_cron job
- Schedule a Postgres function to run every **5 minutes** via `pg_cron`
- The function updates in a single statement:
  - All `ready` Games whose `start_date <= now()` → set state to `active`
  - All `active` Games whose `end_date <= now()` → set state to `ended`
- Use a single `UPDATE ... WHERE` statement per transition (not a loop)

### Client-side fallback
- When the app loads a Game, call `getGameState(game, now)` from the domain logic module on the client
- If the client-derived state differs from `games.state`, re-fetch the Game to get the authoritative DB state
- This handles the up-to-5-minute lag from the cron cadence gracefully

### Completion gate
- Completions can only be inserted when the Game is in `active` state
- This is enforced by an RLS policy (or a Postgres check constraint / trigger) on the `completions` table — not just application logic

## Acceptance criteria

- [ ] `pg_cron` extension is enabled on the Supabase project
- [ ] The scheduled function runs every 5 minutes (verifiable in `cron.job_run_details`)
- [ ] A `ready` Game whose start date is in the past is transitioned to `active` within 5 minutes
- [ ] An `active` Game whose end date is in the past is transitioned to `ended` within 5 minutes
- [ ] Attempting to insert a Completion into a non-`active` Game returns a clear error (not a 500)
- [ ] The transition function handles 0 matching games gracefully (no error)
- [ ] State transitions are idempotent — running the function twice does not cause errors or incorrect state
