import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    include: ["src/**/*.test.ts"],
    // The domain module (and its tests) moved to packages/domain in ticket 12,
    // so apps/api/src has no TS source of its own right now - server logic is
    // SQL/RLS per ADR-0001, verified against a live Supabase instance instead.
    passWithNoTests: true,
    coverage: {
      provider: "v8",
      include: ["src/**/*.ts"],
      exclude: ["src/**/*.test.ts"],
      thresholds: {
        branches: 100,
        functions: 100,
        lines: 100,
        statements: 100,
      },
    },
  },
});
