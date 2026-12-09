import type { NativeStackNavigationProp } from "@react-navigation/native-stack";
import { useNavigation } from "@react-navigation/native";
import { ChevronLeft } from "lucide-react-native";
import { useState } from "react";
import {
  ActivityIndicator,
  Pressable,
  StyleSheet,
  Text,
  TextInput,
  View,
} from "react-native";
import { useSafeAreaInsets } from "react-native-safe-area-context";

import { getAuthErrorMessage } from "../../auth/authErrors";
import { supabase } from "../../lib/supabase";
import type { AuthStackParamList } from "../../navigation/AuthStack";
import { colors } from "../../theme/colors";
import { fonts } from "../../theme/fonts";

export function SignUpScreen() {
  const navigation =
    useNavigation<NativeStackNavigationProp<AuthStackParamList, "SignUp">>();
  const [displayName, setDisplayName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const insets = useSafeAreaInsets();

  async function handleSubmit() {
    if (!displayName || !email || !password || !confirmPassword) {
      setError("Fill in every field to create your account.");
      return;
    }

    if (password !== confirmPassword) {
      setError("Passwords don't match.");
      return;
    }

    setError(null);
    setInfo(null);
    setSubmitting(true);

    const { data, error: signUpError } = await supabase.auth.signUp({
      email,
      password,
      options: {
        // Read by the `handle_new_user` trigger's raw_user_meta_data path
        // (ticket 02) - `full_name` is the same key Google's metadata uses,
        // so it's picked up instead of falling back to the email's local
        // part.
        data: { full_name: displayName },
      },
    });

    setSubmitting(false);

    if (signUpError) {
      setError(getAuthErrorMessage(signUpError));
      return;
    }

    if (!data.session) {
      // Email confirmation is required before a session is issued.
      setInfo("Check your email to confirm your account, then sign in.");
    }
    // Otherwise, SessionProvider/RootNavigator picks up the new session and
    // redirects to the main tabs - no manual navigation here.
  }

  return (
    <View style={styles.container}>
      <Pressable
        style={[styles.backButton, { top: insets.top + 12 }]}
        onPress={() => navigation.goBack()}
        hitSlop={12}
      >
        <ChevronLeft size={24} color={colors.white} />
      </Pressable>

      <Text style={styles.title}>Sign Up</Text>
      <Text style={styles.subtitle}>Start your first quest.</Text>

      {error && <Text style={styles.error}>{error}</Text>}
      {info && <Text style={styles.info}>{info}</Text>}

      <TextInput
        style={styles.input}
        placeholder="Display name"
        placeholderTextColor={colors.textMuted}
        autoCapitalize="words"
        value={displayName}
        onChangeText={setDisplayName}
      />
      <TextInput
        style={styles.input}
        placeholder="Email"
        placeholderTextColor={colors.textMuted}
        autoCapitalize="none"
        autoComplete="email"
        keyboardType="email-address"
        value={email}
        onChangeText={setEmail}
      />
      <TextInput
        style={styles.input}
        placeholder="Password"
        placeholderTextColor={colors.textMuted}
        secureTextEntry
        autoCapitalize="none"
        autoComplete="password-new"
        value={password}
        onChangeText={setPassword}
      />
      <TextInput
        style={styles.input}
        placeholder="Confirm password"
        placeholderTextColor={colors.textMuted}
        secureTextEntry
        autoCapitalize="none"
        autoComplete="password-new"
        value={confirmPassword}
        onChangeText={setConfirmPassword}
      />

      <Pressable
        style={styles.submitButton}
        onPress={handleSubmit}
        disabled={submitting}
      >
        {submitting ? (
          <ActivityIndicator color={colors.navy} />
        ) : (
          <Text style={styles.submitButtonText}>Create Account</Text>
        )}
      </Pressable>

      <Pressable onPress={() => navigation.navigate("SignIn")}>
        <Text style={styles.link}>
          Already have an account?{" "}
          <Text style={styles.linkEmphasis}>Sign in</Text>
        </Text>
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: colors.navy,
    justifyContent: "center",
    paddingHorizontal: 24,
    gap: 12,
  },
  backButton: {
    position: "absolute",
    left: 16,
    padding: 8,
  },
  title: {
    fontFamily: fonts.display,
    fontSize: 32,
    color: colors.white,
  },
  subtitle: {
    fontFamily: fonts.body,
    fontSize: 14,
    color: colors.textMuted,
    marginBottom: 12,
  },
  error: {
    fontFamily: fonts.bodySemiBold,
    color: colors.error,
    marginBottom: 4,
  },
  info: {
    fontFamily: fonts.bodySemiBold,
    color: colors.teal,
    marginBottom: 4,
  },
  input: {
    backgroundColor: colors.inputBackground,
    borderWidth: 1,
    borderColor: colors.inputBorder,
    borderRadius: 12,
    paddingHorizontal: 16,
    paddingVertical: 14,
    color: colors.white,
    fontFamily: fonts.body,
    fontSize: 16,
  },
  submitButton: {
    backgroundColor: colors.amber,
    borderRadius: 12,
    height: 48,
    alignItems: "center",
    justifyContent: "center",
    marginTop: 8,
  },
  submitButtonText: {
    fontFamily: fonts.bodyExtraBold,
    fontSize: 16,
    color: colors.navy,
  },
  link: {
    fontFamily: fonts.body,
    textAlign: "center",
    marginTop: 16,
    color: colors.textMuted,
  },
  linkEmphasis: {
    fontFamily: fonts.bodySemiBold,
    color: colors.amber,
  },
});
