import * as AppleAuthentication from "expo-apple-authentication";
import { Platform } from "react-native";

import { supabase } from "../lib/supabase";

// Apple's native modal only exists on iOS (and only on devices with it
// configured) - there is no Android/web equivalent, unlike Google's
// browser-based flow.
export async function isAppleSignInAvailable(): Promise<boolean> {
  if (Platform.OS !== "ios") {
    return false;
  }

  return AppleAuthentication.isAvailableAsync();
}

// Uses expo-apple-authentication's native credential, not a browser OAuth
// redirect - Apple hands back an identity token directly, which Supabase
// verifies via signInWithIdToken (its documented approach for Expo's Apple
// module - see apps/app/AGENTS.md on fetching current docs).
export async function signInWithApple(): Promise<void> {
  let credential;

  try {
    credential = await AppleAuthentication.signInAsync({
      requestedScopes: [
        AppleAuthentication.AppleAuthenticationScope.FULL_NAME,
        AppleAuthentication.AppleAuthenticationScope.EMAIL,
      ],
    });
  } catch (err) {
    if (
      typeof err === "object" &&
      err !== null &&
      "code" in err &&
      err.code === "ERR_REQUEST_CANCELED"
    ) {
      // User cancelled - not an error to surface.
      return;
    }

    throw err;
  }

  if (!credential.identityToken) {
    throw new Error("Apple sign-in did not return an identity token.");
  }

  const { error } = await supabase.auth.signInWithIdToken({
    provider: "apple",
    token: credential.identityToken,
  });

  if (error) {
    throw error;
  }

  // Apple only ever sends fullName on the very first authorization for this
  // app, so it must be captured here or it's lost for good. This updates the
  // auth user's own metadata only - by this point `handle_new_user` (ticket
  // 02) has already inserted the `profiles` row without it, since that
  // trigger fires once, on insert, before this call can run.
  const fullName = credential.fullName
    ? AppleAuthentication.formatFullName(credential.fullName)
    : null;

  if (fullName) {
    await supabase.auth.updateUser({ data: { full_name: fullName } });
  }
}
