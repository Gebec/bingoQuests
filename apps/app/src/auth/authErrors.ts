import { isAuthApiError, isAuthRetryableFetchError } from "@supabase/supabase-js";

const GENERIC_MESSAGE = "Something went wrong. Please try again.";

// GoTrue error codes - see @supabase/auth-js's ErrorCode union for the full
// list. Only the codes the sign-in/sign-up flows can realistically hit get a
// specific message; anything else falls back to the server's own message, or
// (for non-auth errors) the generic message above.
const MESSAGES_BY_CODE: Record<string, string> = {
  invalid_credentials: "Incorrect email or password. Please try again.",
  user_already_exists:
    "An account with this email already exists. Try signing in instead.",
  email_exists:
    "An account with this email already exists. Try signing in instead.",
  identity_already_exists:
    "An account with this email already exists. Try signing in instead.",
  weak_password: "Password is too weak. Use at least 8 characters.",
  email_address_invalid: "Enter a valid email address.",
  over_request_rate_limit: "Too many attempts. Please wait a moment and try again.",
  over_email_send_rate_limit:
    "Too many attempts. Please wait a moment and try again.",
  email_not_confirmed: "Please confirm your email before signing in.",
  user_banned: "This account has been suspended.",
};

// Maps a sign-in/sign-up failure to a specific, user-facing message - no
// silent failures for wrong password, duplicate email, or network loss
// (ticket 13).
export function getAuthErrorMessage(error: unknown): string {
  if (isAuthRetryableFetchError(error)) {
    return "Network error. Check your connection and try again.";
  }

  if (isAuthApiError(error)) {
    return (error.code && MESSAGES_BY_CODE[error.code]) || error.message;
  }

  return GENERIC_MESSAGE;
}
