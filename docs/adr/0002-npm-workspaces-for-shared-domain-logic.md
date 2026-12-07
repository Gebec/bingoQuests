# 0002: npm workspaces, with the Game Domain Logic module extracted to `packages/domain`

## Status

Accepted (2026-12-07)

## Context

Ticket 03 built the Game Domain Logic module (`generateBoardLayout`,
`detectBingos`, `calculateScore`, `getGameState`) inside `apps/api/src/domain/game.ts`
as pure, I/O-free functions, fully unit tested there. Both `apps/api/README.md`
and `apps/app/README.md` always described this module as shared between
backend and client, but deferred the actual packaging decision to ticket 12
("scaffolds the Expo app... decide and document the packaging approach").

By the time ticket 12 needed to resolve this, there was no monorepo tooling
at all: no root `package.json`, and `apps/api` managed its own
`node_modules`/`package-lock.json` independently. `apps/app` had no code yet.

The two options the ticket named:

- **Copy/symlink with a comment pointing at the source of truth.** Keeps
  `apps/api/src/domain/game.ts` as the one real file; `apps/app` either
  symlinks to it or copies it with a "do not edit, see X" comment. Zero new
  tooling, but a copy drifts silently (nothing fails if someone edits one side
  and forgets the other), and a symlink across `apps/*` with no workspace
  resolver still leaves each app's bundler/type-checker to resolve a path that
  reaches outside its own `node_modules`/`tsconfig` root - fragile with Metro
  and `tsc` both watching narrow project roots.
- **A real shared workspace package.** One canonical location, one
  `package.json`, imported by name (`@bingoquests/domain`) from both apps via
  their own `node_modules` - no bundler/type-checker special-casing, and a
  genuine build error (not silent drift) if an app's import ever breaks.

## Decision

Introduce npm workspaces at the repo root (`"workspaces": ["apps/*", "packages/*"]`)
and extract the domain module - code and tests both - to
`packages/domain` as `@bingoquests/domain`. `apps/api` and `apps/app` both
depend on it as an ordinary workspace dependency (`"@bingoquests/domain": "*"`),
resolved by npm into a symlink in each workspace's `node_modules`.

This meant:

- `apps/api/package-lock.json` and its standalone `node_modules` were removed;
  there is now a single root `package-lock.json` for the whole workspace tree
  (npm workspaces don't support a nested lockfile inside a member package).
- `apps/api/src/domain/` is gone - that module and its test suite now live
  only in `packages/domain/src/`. `apps/api/vitest.config.ts` gained
  `passWithNoTests: true` since `apps/api/src` currently has no TS source of
  its own (server logic is SQL/RLS per ADR-0001, verified against a live
  Supabase instance, not this way).
- `packages/domain` ships TypeScript source directly (`"main": "./src/game.ts"`),
  no build step. This relies on Metro resolving and transforming a workspace
  package's TS source the same way it does `apps/app`'s own - verified by
  running `npx expo export --platform ios` from `apps/app` and confirming the
  bundle actually includes `packages/domain/src/game.ts` (920 modules bundled,
  no resolution errors). `apps/app/metro.config.js` sets `watchFolders` to the
  repo root and adds the root `node_modules` to `resolver.nodeModulesPaths` -
  the standard Expo monorepo setup (https://docs.expo.dev/guides/monorepos/).

## Consequences

- A real import failure (wrong export name, removed function) now breaks
  `tsc`/Metro for whichever app got out of sync, instead of silently drifting
  like a copied file would.
- `packages/domain`'s `vitest.config.ts` keeps the same 100%-coverage
  thresholds `apps/api`'s did, so the one test suite covering
  `generateBoardLayout`/`detectBingos`/`calculateScore`/`getGameState` lives
  and runs in exactly one place. `apps/app/src/data/gameStateFallback.test.ts`
  covers the app's own re-fetch-once orchestration around `getGameState`, not
  the domain logic itself - that stays in `packages/domain`.
- Any future shared, I/O-free logic between `apps/api` and `apps/app` has a
  home (`packages/*`) rather than needing this decision re-litigated.
- `apps/api`'s "Expected layout" section and `apps/app/README.md`'s "Shared
  domain logic" section need updating to point at `packages/domain` instead
  of `apps/api/src/domain` - done alongside this ADR.
