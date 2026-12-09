import type { NativeStackNavigationProp } from "@react-navigation/native-stack";
import { useNavigation } from "@react-navigation/native";
import { Apple } from "lucide-react-native";
import { useEffect, useState } from "react";
import {
  ActivityIndicator,
  Pressable,
  StyleSheet,
  Text,
  View,
} from "react-native";
import { useSafeAreaInsets } from "react-native-safe-area-context";

import { isAppleSignInAvailable, signInWithApple } from "../../auth/appleSignIn";
import { getAuthErrorMessage } from "../../auth/authErrors";
import { signInWithGoogle } from "../../auth/googleSignIn";
import type { AuthStackParamList } from "../../navigation/AuthStack";
import { colors } from "../../theme/colors";
import { fonts } from "../../theme/fonts";
import { QuestHeroIcon } from "./QuestHeroIcon";
import { QuestLogoMark } from "./QuestLogo";

type Provider = "google" | "apple";

export function WelcomeScreen() {
  const navigation =
    useNavigation<NativeStackNavigationProp<AuthStackParamList, "Welcome">>();
  const [appleAvailable, setAppleAvailable] = useState(false);
  const [pending, setPending] = useState<Provider | null>(null);
  const [error, setError] = useState<string | null>(null);
  const insets = useSafeAreaInsets();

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
    <View
      style={[
        styles.container,
        { paddingTop: insets.top + 16, paddingBottom: insets.bottom + 16 },
      ]}
    >
      <View style={styles.brandRow}>
        <QuestLogoMark />
        <Text style={styles.wordmark}>
          Bingo<Text style={styles.wordmarkAccent}>Quest</Text>
        </Text>
      </View>

      <View style={styles.hero}>
        <QuestHeroIcon />
        <Text style={styles.headline}>
          Your next adventure is a square away.
        </Text>
        <Text style={styles.tagline}>
          Complete tasks. Beat your team. Win the quest.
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
            <>
              <Text style={styles.googleGlyph}>G</Text>
              <Text style={styles.providerButtonText}>
                Continue with Google
              </Text>
            </>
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
              <>
                <Apple size={18} color={colors.navy} />
                <Text style={styles.providerButtonText}>
                  Continue with Apple
                </Text>
              </>
            )}
          </Pressable>
        )}

        <Pressable
          onPress={() => navigation.navigate("SignIn")}
          disabled={pending !== null}
        >
          <Text style={styles.ghostLink}>Sign in with Email</Text>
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
    paddingHorizontal: 24,
  },
  brandRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 10,
  },
  wordmark: {
    fontFamily: fonts.display,
    fontSize: 22,
    color: colors.white,
  },
  wordmarkAccent: {
    color: colors.amber,
  },
  hero: {
    flex: 1,
    alignItems: "center",
    justifyContent: "center",
  },
  headline: {
    fontFamily: fonts.display,
    fontSize: 32,
    lineHeight: 38,
    color: colors.white,
    textAlign: "center",
    maxWidth: 300,
  },
  tagline: {
    fontFamily: fonts.body,
    fontSize: 14,
    lineHeight: 22,
    color: colors.textMuted,
    textAlign: "center",
    marginTop: 14,
    maxWidth: 280,
  },
  error: {
    fontFamily: fonts.bodySemiBold,
    color: colors.error,
    textAlign: "center",
    marginBottom: 12,
  },
  buttons: {
    gap: 12,
  },
  providerButton: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    gap: 10,
    backgroundColor: colors.white,
    borderRadius: 12,
    height: 48,
  },
  googleGlyph: {
    fontFamily: fonts.display,
    fontSize: 18,
    color: colors.navy,
  },
  providerButtonText: {
    fontFamily: fonts.bodyExtraBold,
    fontSize: 16,
    color: colors.navy,
  },
  ghostLink: {
    fontFamily: fonts.bodyExtraBold,
    fontSize: 14,
    color: colors.textMuted,
    textAlign: "center",
    paddingVertical: 10,
  },
  signUpLink: {
    fontFamily: fonts.body,
    textAlign: "center",
    color: colors.textMuted,
  },
  signUpLinkEmphasis: {
    fontFamily: fonts.bodySemiBold,
    color: colors.amber,
  },
});
