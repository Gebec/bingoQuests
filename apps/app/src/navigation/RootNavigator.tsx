import { NavigationContainer } from "@react-navigation/native";

import { useSession } from "../auth/SessionProvider";
import { LoadingScreen } from "../screens/LoadingScreen";
import { AuthStack } from "./AuthStack";
import { MainTabs } from "./MainTabs";

// The route guard: no session -> auth stack, valid session -> main tabs.
// useSession re-renders this on every auth state change (sign-in, sign-out,
// token refresh), so the guard is always re-evaluated against the latest
// session, not just on mount.
export function RootNavigator() {
  const { session, isRestoring } = useSession();

  if (isRestoring) {
    return <LoadingScreen />;
  }

  return (
    <NavigationContainer>
      {session ? <MainTabs /> : <AuthStack />}
    </NavigationContainer>
  );
}
