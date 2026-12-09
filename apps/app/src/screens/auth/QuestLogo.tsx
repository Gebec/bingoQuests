import { Compass } from "lucide-react-native";
import { StyleSheet, View } from "react-native";

import { colors } from "../../theme/colors";

// The small rotated lockup used in headers: a 2x2 amber tile with a compass
// glyph, mirroring the Lovable prototype's navbar mark (one rotated square,
// one bg-background cell, two bg-accent cells, a compass icon).
export function QuestLogoMark({ size = 40 }: { size?: number }) {
  return (
    <View style={[styles.mark, { width: size, height: size }]}>
      <View style={styles.markGrid}>
        <View style={[styles.markCell, { backgroundColor: colors.navy }]} />
        <View style={[styles.markCell, { backgroundColor: colors.teal }]} />
        <View style={[styles.markCell, { backgroundColor: colors.teal }]} />
        <View style={[styles.markCell, styles.markCompassCell]}>
          <Compass size={size * 0.32} color={colors.navy} strokeWidth={2.5} />
        </View>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  mark: {
    backgroundColor: colors.amber,
    borderRadius: 10,
    padding: 5,
    transform: [{ rotate: "3deg" }],
    shadowColor: "#A55F00",
    shadowOffset: { width: 0, height: 4 },
    shadowOpacity: 1,
    shadowRadius: 0,
    elevation: 4,
  },
  markGrid: {
    flex: 1,
    flexDirection: "row",
    flexWrap: "wrap",
    gap: 2,
  },
  markCell: {
    width: "47%",
    height: "47%",
    borderRadius: 2,
  },
  markCompassCell: {
    alignItems: "center",
    justifyContent: "center",
    backgroundColor: "transparent",
  },
});
