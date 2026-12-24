enum ChessPieceType { pawn, knight, king, queen, rook, bishop }

class ChessPiece {
  final ChessPieceType type;
  final bool isWhite;

  const ChessPiece({required this.type, required this.isWhite});
}
