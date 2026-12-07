import { createBottomTabNavigator } from "@react-navigation/bottom-tabs";

import { AlertsScreen } from "../screens/main/AlertsScreen";
import { HomeScreen } from "../screens/main/HomeScreen";
import { MyGamesScreen } from "../screens/main/MyGamesScreen";
import { ProfileScreen } from "../screens/main/ProfileScreen";

export type MainTabParamList = {
  Home: undefined;
  MyGames: undefined;
  Alerts: undefined;
  Profile: undefined;
};

const Tab = createBottomTabNavigator<MainTabParamList>();

export function MainTabs() {
  return (
    <Tab.Navigator>
      <Tab.Screen
        name="Home"
        component={HomeScreen}
        options={{ title: "Home" }}
      />
      <Tab.Screen
        name="MyGames"
        component={MyGamesScreen}
        options={{ title: "My Games" }}
      />
      <Tab.Screen
        name="Alerts"
        component={AlertsScreen}
        options={{ title: "Alerts" }}
      />
      <Tab.Screen
        name="Profile"
        component={ProfileScreen}
        options={{ title: "Profile" }}
      />
    </Tab.Navigator>
  );
}
