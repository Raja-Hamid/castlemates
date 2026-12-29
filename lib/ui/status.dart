import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';

/// What the players are told: whose turn it is or who has won, and below it
/// what has just happened. The phone may have been out of the player's sight,
/// so the other side's move is put into words.
///
/// [blocked] is the piece the player has just picked, if it cannot move.
({String headline, String detail}) statusOf(
  ChessGame game, {
  ChessPieceType? blocked,
}) {
  final side = _side(game.isWhiteTurn), other = _side(!game.isWhiteTurn);
  return switch (game.status) {
    GameStatus.playing => (
      headline: "$side to move",
      detail: blocked != null
          ? game.isCheck
                ? "This ${blocked.name} can’t stop the check"
                : "This ${blocked.name} can’t move right now"
          : !game.hasStarted
          ? "Tap a piece to see where it can go"
          : "${game.isCheck ? "Check! " : ""}${_lastMove(game, other)}",
    ),
    GameStatus.checkmate => (
      headline: "$other wins",
      detail: "Checkmate in ${movesIn(game)}",
    ),
    GameStatus.stalemate => (
      headline: "It’s a draw",
      detail: "$side has no legal move",
    ),
    GameStatus.insufficientMaterial => (
      headline: "It’s a draw",
      detail: "Too few pieces left to checkmate",
    ),
    GameStatus.threefoldRepetition => (
      headline: "It’s a draw",
      detail: "The same position came up three times",
    ),
    GameStatus.fiftyMoveRule => (
      headline: "It’s a draw",
      detail: "50 moves without a capture or pawn move",
    ),
  };
}

/// How long the game is, as players count: White's turn and Black's together
/// are one move.
String movesIn(ChessGame game) {
  final moves = (game.moves.length + 1) ~/ 2;
  return moves == 1 ? "1 move" : "$moves moves";
}

/// Where the players left off, for the main menu.
String gameSoFar(ChessGame game) =>
    "${_side(game.isWhiteTurn)} to move, ${movesIn(game)} in";

String _side(bool white) => white ? "White" : "Black";

String _lastMove(ChessGame game, String side) {
  final (:from, :to, :promoteTo) = game.lastMove!;
  final piece = game.pieceAt(to)!.type;
  final captured = game.lastCaptured;
  if (promoteTo != null) {
    final taking = captured == null ? "" : "took a ${captured.name} and ";
    return "$side’s pawn ${taking}became a ${promoteTo.name}";
  }
  if (piece == ChessPieceType.king && (from.column - to.column).abs() == 2) {
    return "$side castled";
  }
  return captured == null
      ? "$side’s ${piece.name} moved to ${to.name}"
      : "$side’s ${piece.name} took a ${captured.name} on ${to.name}";
}
