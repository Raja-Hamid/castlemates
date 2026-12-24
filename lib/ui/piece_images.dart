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
}
