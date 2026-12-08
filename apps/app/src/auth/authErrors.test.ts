import { AuthApiError, AuthRetryableFetchError } from "@supabase/supabase-js";
import { expect, it } from "vitest";

import { getAuthErrorMessage } from "./authErrors";

it("maps wrong-password / unrecognized credentials to a specific message", () => {
  const error = new AuthApiError(
    "Invalid login credentials",
    400,
    "invalid_credentials",
  );

  expect(getAuthErrorMessage(error)).toBe(
    "Incorrect email or password. Please try again.",
  );
});

it("maps an already-registered email (sign-up) to a specific message", () => {
  const error = new AuthApiError(
    "User already registered",
    422,
    "user_already_exists",
  );

  expect(getAuthErrorMessage(error)).toBe(
    "An account with this email already exists. Try signing in instead.",
  );
});

it("maps the email_exists code the same way as user_already_exists", () => {
  const error = new AuthApiError(
    "Email address already exists",
    422,
    "email_exists",
  );

  expect(getAuthErrorMessage(error)).toBe(
    "An account with this email already exists. Try signing in instead.",
  );
});

it("maps a weak password to a specific message", () => {
  const error = new AuthApiError(
    "Password should be at least 8 characters",
    422,
    "weak_password",
  );

  expect(getAuthErrorMessage(error)).toBe(
    "Password is too weak. Use at least 8 characters.",
  );
});

it("maps an invalid email address to a specific message", () => {
  const error = new AuthApiError(
    "Unable to validate email address: invalid format",
    400,
    "email_address_invalid",
  );

  expect(getAuthErrorMessage(error)).toBe("Enter a valid email address.");
});

it("maps rate limiting to a specific message", () => {
  const error = new AuthApiError(
    "Request rate limit reached",
    429,
    "over_request_rate_limit",
  );

  expect(getAuthErrorMessage(error)).toBe(
    "Too many attempts. Please wait a moment and try again.",
  );
});

it("maps a retryable fetch error to a network-specific message", () => {
  const error = new AuthRetryableFetchError("Failed to fetch", 0);

  expect(getAuthErrorMessage(error)).toBe(
    "Network error. Check your connection and try again.",
  );
});

it("falls back to the error's own message for an unrecognized auth error code", () => {
  const error = new AuthApiError("Something unusual happened", 400, "conflict");

  expect(getAuthErrorMessage(error)).toBe("Something unusual happened");
});

it("falls back to a generic message for a non-auth error", () => {
  expect(getAuthErrorMessage(new Error("boom"))).toBe(
    "Something went wrong. Please try again.",
  );
  expect(getAuthErrorMessage("boom")).toBe(
    "Something went wrong. Please try again.",
  );
});
