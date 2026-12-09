import { Compass, Flag, Star } from "lucide-react-native";
import { StyleSheet, View } from "react-native";

import { colors } from "../../theme/colors";

const SIZE = 180;
const CARD_SIZE = 108;

// A 3x3 bingo card with its main diagonal highlighted amber and a compass
// in the center cell - a literal Bingo, matching the Lovable prototype's
// hero graphic (two rotated frames behind a card grid, with Star/Flag
// badges at the corners).
export function QuestHeroIcon() {
  return (
    <View style={styles.wrapper}>
      <View style={[styles.frame, styles.frameBack]} />
      <View style={[styles.frame, styles.frameFront]} />

      <View style={styles.card}>
        {Array.from({ length: 9 }, (_, index) => {
          const isDiagonal = index === 0 || index === 4 || index === 8;

          return (
            <View
              key={index}
              style={[styles.cell, isDiagonal && styles.cellActive]}
            >
              {index === 4 && (
                <Compass size={20} color={colors.navy} strokeWidth={2.5} />
              )}
            </View>
          );
        })}
      </View>

      <Star
        size={22}
        color={colors.amber}
        fill={colors.amber}
        style={styles.star}
      />
      <Flag size={22} color={colors.teal} style={styles.flag} />
    </View>
  );
}

const styles = StyleSheet.create({
  wrapper: {
    width: SIZE,
    height: SIZE,
    alignItems: "center",
    justifyContent: "center",
    marginBottom: 28,
  },
  frame: {
    position: "absolute",
    borderRadius: 24,
    borderWidth: 2,
  },
  frameBack: {
    top: 8,
    left: 8,
    right: 8,
    bottom: 8,
    borderColor: "rgba(45, 212, 191, 0.4)",
    backgroundColor: colors.navySecondary,
    transform: [{ rotate: "6deg" }],
  },
  frameFront: {
    top: 24,
    left: 24,
    right: 24,
    bottom: 24,
    borderColor: "rgba(245, 166, 35, 0.6)",
    backgroundColor: colors.navy,
    transform: [{ rotate: "-6deg" }],
  },
  card: {
    width: CARD_SIZE,
    height: CARD_SIZE,
    backgroundColor: colors.white,
    borderRadius: 18,
    padding: 10,
    flexDirection: "row",
    flexWrap: "wrap",
    gap: 5,
    shadowColor: "#000",
    shadowOffset: { width: 0, height: 8 },
    shadowOpacity: 0.25,
    shadowRadius: 12,
    elevation: 6,
  },
  cell: {
    width: 26,
    height: 26,
    borderRadius: 6,
    backgroundColor: colors.navySecondary,
  },
  cellActive: {
    backgroundColor: colors.amber,
    alignItems: "center",
    justifyContent: "center",
  },
  star: {
    position: "absolute",
    top: 8,
    right: 4,
  },
  flag: {
    position: "absolute",
    bottom: 4,
    left: 4,
  },
});
