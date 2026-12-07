import { defineConfig } from "vitest/config";

// Covers pure, non-UI logic only (e.g. src/data) - no UI/component tests in
// v1 (see README.md#testing).
export default defineConfig({
  test: {
    include: ["src/**/*.test.ts"],
  },
});
