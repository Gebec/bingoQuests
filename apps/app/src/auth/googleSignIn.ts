import { makeRedirectUri } from "expo-auth-session";
import * as WebBrowser from "expo-web-browser";

import { supabase } from "../lib/supabase";

// GoTrue's implicit flow returns tokens in the URL fragment (`#access_token=
// ...`), not the query string, so a plain `new URL(...).searchParams` won't
// see them - this checks the fragment first and falls back to the query
// string for a provider error reported that way instead.
function getRedirectParams(redirectUrl: string): URLSearchParams {
  const hashIndex = redirectUrl.indexOf("#");
  const queryIndex = redirectUrl.indexOf("?");
  const index = hashIndex !== -1 ? hashIndex : queryIndex;

  return new URLSearchParams(index === -1 ? "" : redirectUrl.slice(index + 1));
}

// Required so the auth session's browser tab/popup closes itself once the
// OAuth provider redirects back - see expo-web-browser's docs for
// openAuthSessionAsync.
WebBrowser.maybeCompleteAuthSession();

// Google has no native Expo module equivalent to expo-apple-authentication,
// so this drives Supabase's generic web-based OAuth flow instead: open the
// provider's consent page in an in-app browser tab, and recover the session
// from the deep-link redirect back into the app (Supabase's documented
// pattern for Expo - see apps/app/AGENTS.md on fetching current docs).
export async function signInWithGoogle(): Promise<void> {
  const redirectTo = makeRedirectUri();

  const { data, error } = await supabase.auth.signInWithOAuth({
    provider: "google",
    options: { redirectTo, skipBrowserRedirect: true },
  });

  if (error) {
    throw error;
  }

  if (!data.url) {
    throw new Error("Supabase did not return a Google sign-in URL.");
  }

  const result = await WebBrowser.openAuthSessionAsync(data.url, redirectTo);

  if (result.type !== "success") {
    // User closed the browser tab or cancelled - not an error to surface.
    return;
  }

  const params = getRedirectParams(result.url);
  const errorCode = params.get("error") ?? params.get("error_code");

  if (errorCode) {
    throw new Error(errorCode);
  }

  const accessToken = params.get("access_token");
  const refreshToken = params.get("refresh_token");

  if (!accessToken || !refreshToken) {
    throw new Error("Google sign-in did not return a session.");
  }

  const { error: sessionError } = await supabase.auth.setSession({
    access_token: accessToken,
    refresh_token: refreshToken,
  });

  if (sessionError) {
    throw sessionError;
  }
}
