import 'package:material_ui/material_ui.dart';

/// The two glazes of the app icon, and the clay between them.
class CustomColors {
  static const Color cream = Color(0xFFFFEBCF);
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
