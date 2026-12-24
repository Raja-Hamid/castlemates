import 'package:chess/game/piece.dart';

extension PieceImage on ChessPieceType {
  /// One image per type, shared by both sides and tinted when drawn.
  String get imagePath => switch (this) {
        ChessPieceType.pawn => 'assets/images/Chess Icons/Pawn.svg',
        ChessPieceType.knight => 'assets/images/Chess Icons/Knight.svg',
        ChessPieceType.king => 'assets/images/Chess Icons/King.svg',
        ChessPieceType.queen => 'assets/images/Chess Icons/Queen.svg',
        ChessPieceType.rook => 'assets/images/Chess Icons/Rook.svg',
        ChessPieceType.bishop => 'assets/images/Chess Icons/Bishop.svg',
      };

  /// How large to draw the piece. The images are cropped to the piece, so
  /// without this a pawn would be as tall as a king.
  double get relativeSize => switch (this) {
        ChessPieceType.king || ChessPieceType.queen => 1,
        ChessPieceType.bishop || ChessPieceType.knight => 0.92,
        ChessPieceType.rook => 0.86,
        ChessPieceType.pawn => 0.8,
      };
}
