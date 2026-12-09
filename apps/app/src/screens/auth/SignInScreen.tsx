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

export function SignInScreen() {
  const navigation =
    useNavigation<NativeStackNavigationProp<AuthStackParamList, "SignIn">>();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const insets = useSafeAreaInsets();

  async function handleSubmit() {
    if (!email || !password) {
      setError("Enter your email and password.");
      return;
    }

    setError(null);
    setSubmitting(true);

    const { error: signInError } = await supabase.auth.signInWithPassword({
      email,
      password,
    });

    setSubmitting(false);

    if (signInError) {
      setError(getAuthErrorMessage(signInError));
    }
    // On success, SessionProvider/RootNavigator picks up the new session
    // and redirects to the main tabs - no manual navigation here.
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

      <Text style={styles.title}>Sign In</Text>
      <Text style={styles.subtitle}>Pick up right where you left off.</Text>

      {error && <Text style={styles.error}>{error}</Text>}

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
        autoComplete="password"
        value={password}
        onChangeText={setPassword}
      />

      <Pressable
        style={styles.submitButton}
        onPress={handleSubmit}
        disabled={submitting}
      >
        {submitting ? (
          <ActivityIndicator color={colors.navy} />
        ) : (
          <Text style={styles.submitButtonText}>Sign In</Text>
        )}
      </Pressable>

      <Pressable onPress={() => navigation.navigate("SignUp")}>
        <Text style={styles.link}>
          Don&apos;t have an account?{" "}
          <Text style={styles.linkEmphasis}>Sign up</Text>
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
