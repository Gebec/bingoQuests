-- Game state transitions (Ready -> Active -> Ended) via pg_cron, + the
-- Completion gate that depends on the Game actually being Active.
-- See .scratch/bingoquest-app/issues/07-game-state-transitions.md for the ticket this implements.

-- ============================================================================
-- pg_cron: advance Game states every 5 minutes
-- ============================================================================

create extension if not exists pg_cron;

-- SECURITY INVOKER (the default, but spelled out explicitly here to match
-- every other table-touching function in this app's migrations): pg_cron
-- runs scheduled jobs as the role that called cron.schedule() below, which
-- during migration/reset is the superuser `postgres` - already bypasses
-- RLS, so DEFINER buys nothing here. Calling this manually as an ordinary
-- authenticated user is
-- also harmless: SECURITY INVOKER means the UPDATEs below still have to pass
-- games_update_leader's RLS row-by-row, so a non-Leader's call just updates
-- zero rows, and a Leader's call can only ever advance a Game whose own
-- start_date/end_date already genuinely qualifies - there's no caller-supplied
-- input to spoof, so "who ran it" never changes which rows are eligible.
--
-- Two separate single-statement UPDATEs (ticket's "a single UPDATE ... WHERE
-- statement per transition (not a loop)"), each naturally a no-op - not an
-- error - when zero rows match, which is what makes repeated/overlapping
-- runs idempotent. Running them in this order means a Game whose start_date
-- AND end_date are both already due advances ready -> active -> ended within
-- the same call, which is correct catch-up behaviour (e.g. after downtime),
-- not a bug.
create function public.advance_game_states()
returns void
language plpgsql
security invoker
as $$
begin
  update public.games
  set state = 'active'
  where state = 'ready' and start_date <= now();

  update public.games
  set state = 'ended'
  where state = 'active' and end_date <= now();
end;
$$;

-- cron.schedule upserts by job name, so re-running this migration (e.g. via
-- `supabase db reset`, which replays every migration from scratch) updates
-- the existing job rather than erroring or creating a duplicate. The command
-- string is schema-qualified (public.advance_game_states) because pg_cron
-- jobs run with their own search_path, not this migration's.
select cron.schedule(
  'advance-game-states',
  '*/5 * * * *',
  $$select public.advance_game_states();$$
);

-- ============================================================================
-- Completion gate: a Completion can only be inserted while its Game is Active
-- ============================================================================

-- Tightens completions_insert_own (ticket 01), which only checked
-- `member_id = auth.uid()` and had no notion of Game state at all. Per this
-- ticket's own "enforced by an RLS policy ... not just application logic",
-- RLS alone is the chosen mechanism here (unlike tickets 05/06's mutation
-- functions, which added a wrapper specifically for a *friendlier* error on
-- top of RLS that already authorized the same thing) - a RLS WITH CHECK
-- failure on INSERT raises 42501, which PostgREST maps to 403, never 500,
-- satisfying this ticket's "clear error (not a 500)" criterion directly.
-- Ticket 08 (Completions API, blocked by this one) is where a friendlier
-- wrapper function, if wanted, belongs - it explicitly defers to "RLS /
-- trigger from ticket 07" for this exact check rather than redoing it.
drop policy completions_insert_own on public.completions;

create policy completions_insert_own on public.completions
  for insert to authenticated with check (
    member_id = auth.uid()
    and exists (
      select 1 from public.games g
      where g.id = completions.game_id and g.state = 'active'
    )
  );
