# 0001: Server-side Team operations are Postgres RPC functions, not Edge Functions

## Status

Accepted (2026-11-30)

## Context

`apps/api/README.md` documented Supabase Edge Functions as the mechanism for
server-side operations ("Server-side operations — Team creation/invite/join,
Board shuffle preview + Game launch..."). `.scratch/bingoquest-app/spec.md`
explicitly deferred integration tests "until... the backend choice is
confirmed" — nothing in the repo had actually built an Edge Function yet
(`supabase/functions/` was empty) by the time ticket 04 (Teams: create,
invite code, join, list) needed to pick a real mechanism.

Every operation ticket 04 needed (create a Team with a unique invite code,
retrying on collision; join by code, idempotently; list a user's Teams with
derived member counts and Game state; get a Team by id, membership-gated) is
pure SQL/RLS — reading and writing rows the schema (ticket 01) and its RLS
policies already describe. None of them call an external service or need
non-SQL logic.

## Decision

Implement these operations as Postgres functions (`create_team`,
`join_team_by_invite_code`, `list_my_teams`, `get_team_by_id`), called from
clients via `supabase-js`'s `.rpc()`, defined in versioned migrations
alongside the schema. `supabase/functions/` (Edge Functions, Deno) stays
reserved for an operation that genuinely needs an external call or a runtime
SQL can't express — none has arisen yet.

This was confirmed with the user (not decided unilaterally) before
implementation, specifically because it reverses what the README had
previously documented as "the" architecture.

## Consequences

- No second runtime (Deno) or test strategy (`deno test`,
  `supabase functions serve`) needed yet. These RPC functions are verified
  the same way the schema and auth triggers were (tickets 01/02): against a
  local Supabase instance, with real signed-up users calling the functions
  over HTTP with their own JWTs, so RLS is actually exercised rather than
  bypassed.
- The collision-retry loop for `create_team`'s invite code is a natural,
  atomic `BEGIN...EXCEPTION WHEN unique_violation` loop in `plpgsql` — this
  would have been a separate concern to get right (likely a client-side
  retry, with its own race-condition exposure) if this logic lived in an
  Edge Function or further out.
- `SECURITY DEFINER` is used on exactly two functions (`create_team`,
  `join_team_by_invite_code`), each justified inline in the migration: both
  only ever write rows scoped to `auth.uid()`, so bypassing RLS there isn't a
  privilege escalation, only a way to sidestep an RLS/`RETURNING` interaction
  and a chicken-and-egg membership-lookup problem respectively.
- If a future operation genuinely needs an external call (e.g. dispatching a
  push notification) or logic that doesn't fit SQL well, it can still become
  an Edge Function — this decision doesn't foreclose that, it just means SQL
  is the default for anything that's pure data access under RLS.
- `apps/api/README.md`'s "Expected layout" section and its new Teams section
  were updated to reflect this; see also
  `.scratch/bingoquest-app/issues/04-teams-api.md`.
