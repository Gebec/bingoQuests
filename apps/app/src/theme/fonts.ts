import { useFonts } from "expo-font";

// Imported from each weight's own subdirectory, not the package's index -
// that barrel re-exports every weight (and italic) as a top-level
// `require(...)`, so importing it at all would bundle both packages in
// full (30 files, ~7MB combined) instead of just the 4 this app uses.
import { Nunito_900Black } from "@expo-google-fonts/nunito/900Black";
import { PlusJakartaSans_400Regular } from "@expo-google-fonts/plus-jakarta-sans/400Regular";
import { PlusJakartaSans_600SemiBold } from "@expo-google-fonts/plus-jakarta-sans/600SemiBold";
import { PlusJakartaSans_800ExtraBold } from "@expo-google-fonts/plus-jakarta-sans/800ExtraBold";

// Matches the Lovable prototype's type system: Nunito (display/headlines,
// black weight) + Plus Jakarta Sans (body/UI) - see --font-display /
// --font-sans in the prototype's CSS.
export const fonts = {
  display: "Nunito_900Black",
  body: "PlusJakartaSans_400Regular",
  bodySemiBold: "PlusJakartaSans_600SemiBold",
  bodyExtraBold: "PlusJakartaSans_800ExtraBold",
};

export function useAppFonts(): boolean {
  const [loaded] = useFonts({
    Nunito_900Black,
    PlusJakartaSans_400Regular,
    PlusJakartaSans_600SemiBold,
    PlusJakartaSans_800ExtraBold,
  });

  return loaded;
}
