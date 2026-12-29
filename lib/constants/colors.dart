import 'package:material_ui/material_ui.dart';

/// The two glazes of the app icon, and the clay between them.
class CustomColors {
  static const Color cream = Color(0xFFFFEBCF);

  /// For what lies on cream without being a button.
  static const Color creamShade = Color(0xFFF8D9B2);
  static const Color persimmon = Color(0xFFE94B25);
  static const Color aubergine = Color(0xFF451539);

  /// Black's pieces: the aubergine glaze, laid on thicker.
  static const Color darkGlaze = Color(0xFF35102C);

  static const Color lightTile = Color(0xFFD07A5C);
  static const Color darkTile = Color(0xFF8E2F22);

  /// Lighter, as flat pieces have no gloss or shadow to stand out by.
  static const Color flatDarkTile = Color(0xFFAE4A33);
  static const Color board = Color(0xFFFFEBCF);

  static const Color selected = Color(0xFFEE9F1E);
  static const Color lastMove = Color(0xFFE5A83C);
  static const Color check = Color(0xFFD0103A);

  /// The country around the board, by day for White and by night for Black.
  static const Color daySky = Color(0xFFD93A17);
  static const Color dayHaze = Color(0xFFFFA45C);
  static const Color dayGround = Color(0xFFDD4722);
  static const Color dayLeaves = Color(0xFF9C2418);
  static const Color sun = Color(0xFFFFD48A);
  static const Color nightSky = Color(0xFF220A26);
  static const Color nightHaze = Color(0xFF93345F);
  static const Color nightGround = Color(0xFF47163B);
  static const Color nightLeaves = Color(0xFF260A24);
  static const Color lamp = Color(0xFFFFB347);
  static const Color roof = Color(0xFF7A2350);

  /// Behind text that lies over the country.
  static Color sky({required bool isDay}) => isDay ? daySky : nightSky;

  /// The room takes the colour of whoever is playing, or has won.
  static Color room({required bool isWhites}) =>
      isWhites ? persimmon : aubergine;

  static Color tile({
    required bool isLight,
    bool isFlat = false,
    bool isSelected = false,
    bool isLastMove = false,
    bool isCheckedKing = false,
  }) {
    if (isSelected) return selected;
    if (isCheckedKing) return check;
    final plain = isLight
        ? lightTile
        : isFlat
        ? flatDarkTile
        : darkTile;
    return isLastMove ? Color.lerp(plain, lastMove, 0.75)! : plain;
  }
}
