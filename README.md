# BingoQuests

A team-based competitive bingo game where players complete real-world tasks (sports, travel, reading, experiences) to score points. A Leader creates a Team and a Game with a bingo Board of Tasks; Members compete to complete Cells, score Bingos and Blackouts, and climb the Leaderboard before the Game ends.

See [`CONTEXT.md`](./CONTEXT.md) for the domain glossary, scoring rules, and key design decisions, and [`.scratch/bingoquest-app/spec.md`](./.scratch/bingoquest-app/spec.md) for the full app spec and user stories.

## Monorepo layout

```
apps/
  api/   — Backend (Supabase: schema, RLS, Edge Functions, migrations)
  app/   — Frontend (React Native / Expo app)
packages/
  domain/  — Shared domain logic (board generation, Bingo detection, scoring, game state), used by both apps
docs/
  agents/  — conventions for AI agents working in this repo (issue tracker, triage labels, domain docs)
  adr/     — architectural decisions (see ADR-0002 for why this is an npm workspace)
.scratch/
  bingoquest-app/  — feature spec and implementation issues (local issue tracker)
```

This is an npm workspace (`npm install` at the repo root installs for every
app and package).

Each app has its own README with setup and development instructions:

- [`apps/api/README.md`](./apps/api/README.md)
- [`apps/app/README.md`](./apps/app/README.md)

## Stack

- **Backend**: [Supabase](https://supabase.com) — Postgres, Auth, Storage, Realtime, Edge Functions.
- **Frontend**: React Native via [Expo](https://expo.dev), targeting iOS and Android.
- **Shared domain logic**: pure, I/O-free game rules (board generation, Bingo detection, scoring, game state) in [`packages/domain`](./packages/domain) — the primary test seam, used by both client and server.

## Where work is tracked

Implementation issues for the current build live under [`.scratch/bingoquest-app/issues/`](./.scratch/bingoquest-app/issues/), one file per ticket. See [`docs/agents/issue-tracker.md`](./docs/agents/issue-tracker.md) and [`docs/agents/triage-labels.md`](./docs/agents/triage-labels.md) for conventions.

## Visual reference

The [Lovable prototype](https://id-preview--2dbdaef1-cd12-4f25-84be-b30b03a68711.lovable.app/) is the visual reference for all screens (use "Sign in with Email" to bypass auth).
