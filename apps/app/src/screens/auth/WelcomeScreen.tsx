import type { NativeStackNavigationProp } from "@react-navigation/native-stack";
import { useNavigation } from "@react-navigation/native";
import { useEffect, useState } from "react";
import {
  ActivityIndicator,
  Pressable,
  StyleSheet,
  Text,
  View,
} from "react-native";

import { isAppleSignInAvailable, signInWithApple } from "../../auth/appleSignIn";
import { getAuthErrorMessage } from "../../auth/authErrors";
import { signInWithGoogle } from "../../auth/googleSignIn";
import type { AuthStackParamList } from "../../navigation/AuthStack";
import { colors } from "../../theme/colors";

type Provider = "google" | "apple";

export function WelcomeScreen() {
  const navigation =
    useNavigation<NativeStackNavigationProp<AuthStackParamList, "Welcome">>();
  const [appleAvailable, setAppleAvailable] = useState(false);
  const [pending, setPending] = useState<Provider | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    isAppleSignInAvailable().then(setAppleAvailable);
  }, []);

  async function handleProvider(provider: Provider) {
    setError(null);
    setPending(provider);

    try {
      if (provider === "google") {
        await signInWithGoogle();
      } else {
        await signInWithApple();
      }
    } catch (err) {
      setError(getAuthErrorMessage(err));
    } finally {
      setPending(null);
    }
  }

  return (
    <View style={styles.container}>
      <View style={styles.hero}>
        <Text style={styles.title}>BingoQuest</Text>
        <Text style={styles.tagline}>
          Your next adventure is a square away.
        </Text>
      </View>

      {error && <Text style={styles.error}>{error}</Text>}

      <View style={styles.buttons}>
        <Pressable
          style={styles.providerButton}
          onPress={() => handleProvider("google")}
          disabled={pending !== null}
        >
          {pending === "google" ? (
            <ActivityIndicator color={colors.navy} />
          ) : (
            <Text style={styles.providerButtonText}>
              Continue with Google
            </Text>
          )}
        </Pressable>

        {appleAvailable && (
          <Pressable
            style={styles.providerButton}
            onPress={() => handleProvider("apple")}
            disabled={pending !== null}
          >
            {pending === "apple" ? (
              <ActivityIndicator color={colors.navy} />
            ) : (
              <Text style={styles.providerButtonText}>
                Continue with Apple
              </Text>
            )}
          </Pressable>
        )}

        <Pressable
          style={styles.emailButton}
          onPress={() => navigation.navigate("SignIn")}
          disabled={pending !== null}
        >
          <Text style={styles.emailButtonText}>Sign in with Email</Text>
        </Pressable>

        <Pressable
          onPress={() => navigation.navigate("SignUp")}
          disabled={pending !== null}
        >
          <Text style={styles.signUpLink}>
            New to BingoQuest? <Text style={styles.signUpLinkEmphasis}>Sign up</Text>
          </Text>
        </Pressable>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: colors.navy,
    justifyContent: "space-between",
    paddingHorizontal: 24,
    paddingVertical: 48,
  },
  hero: {
    alignItems: "center",
    marginTop: 48,
  },
  title: {
    fontSize: 32,
    fontWeight: "700",
    color: colors.white,
  },
  tagline: {
    marginTop: 12,
    fontSize: 16,
    color: colors.textMuted,
    textAlign: "center",
  },
  error: {
    color: colors.error,
    textAlign: "center",
    marginBottom: 12,
  },
  buttons: {
    gap: 12,
  },
  providerButton: {
    backgroundColor: colors.white,
    borderRadius: 12,
    paddingVertical: 14,
    alignItems: "center",
  },
  providerButtonText: {
    fontSize: 16,
    fontWeight: "600",
    color: colors.navy,
  },
  emailButton: {
    borderRadius: 12,
    borderWidth: 1,
    borderColor: colors.inputBorder,
    paddingVertical: 14,
    alignItems: "center",
  },
  emailButtonText: {
    fontSize: 16,
    fontWeight: "600",
    color: colors.white,
  },
  signUpLink: {
    textAlign: "center",
    marginTop: 8,
    color: colors.textMuted,
  },
  signUpLinkEmphasis: {
    color: colors.amber,
    fontWeight: "600",
  },
});
