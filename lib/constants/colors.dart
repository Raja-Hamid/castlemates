import 'package:material_ui/material_ui.dart';

/// Every colour a piece can stand on is a mid-tone, so that white and black
/// pieces both have a contrast of at least 3:1 against it.
class CustomColors {
  static const Color backgroundColor = Color(0xFF757575);
  static const Color lightSquare = Color(0xFF929292);
  static const Color darkSquare = Color(0xFF5E5E5E);
  static const Color selectedSquare = Color(0xFF388E3C);

  /// The squares of the last move, on light and on dark squares.
  static const Color lastMoveLight = Color(0xFF5B8DC0);
  static const Color lastMoveDark = Color(0xFF3B6EA5);
  static const Color checkedKing = Color(0xFFD32F2F);

  /// Legal moves, always outlined in white to stand out on every square.
  static const Color moveMarker = Color(0xFF1B5E20);
}
