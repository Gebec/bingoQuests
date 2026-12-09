import { SafeAreaProvider } from "react-native-safe-area-context";

import { SessionProvider } from "./src/auth/SessionProvider";
import { RootNavigator } from "./src/navigation/RootNavigator";
import { LoadingScreen } from "./src/screens/LoadingScreen";
import { useAppFonts } from "./src/theme/fonts";

export default function App() {
  const fontsLoaded = useAppFonts();

  if (!fontsLoaded) {
    return <LoadingScreen />;
  }

  return (
    <SafeAreaProvider>
      <SessionProvider>
        <RootNavigator />
      </SessionProvider>
    </SafeAreaProvider>
  );
}
