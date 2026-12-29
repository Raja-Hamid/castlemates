import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/ui/status.dart';
import 'package:flutter_test/flutter_test.dart';

String detailAfter(String moves) =>
    statusOf(ChessGame.fromMoves(moves.split(' '))).detail;

void main() {
  test('the last move is put into words', () {
    for (final (moves, words) in [
      ('e2e4', 'White’s pawn moved to e4'),
      ('e2e4 b8c6', 'Black’s knight moved to c6'),
      ('e2e4 d7d5 e4d5', 'White’s pawn took a pawn on d5'),
      ('e2e4 d7d5 e4d5 d8d5', 'Black’s queen took a pawn on d5'),
      ('e2e4 a7a6 e4e5 d7d5 e5d6', 'White’s pawn took a pawn on d6'),
      ('e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 e1g1', 'White castled'),
      ('d2d4 d7d5 b1c3 b8c6 c1e3 c8e6 d1d2 d8d7 e1c1', 'White castled'),
      ('e2e4 e7e5 e1e2', 'White’s king moved to e2'),
      ('e2e4 d7d5 f1b5', 'Check! White’s bishop moved to b5'),
      (
        'a2a4 b7b5 a4b5 a7a6 b5a6 c8b7 a6b7 h7h6 b7a8q',
        'White’s pawn took a rook and became a queen',
      ),
    ]) {
      expect(detailAfter(moves), words, reason: moves);
    }
  });

  test('undo describes the move before', () {
    final game = ChessGame.fromMoves('e2e4 d7d5 e4d5 g8f6'.split(' '));
    expect(
      statusOf(game.beforeLastMove()).detail,
      'White’s pawn took a pawn on d5',
    );
    expect(ChessGame.copy(game.beforeLastMove()).lastCaptured, isNotNull);
  });

  test('checkmate tells who won and how long it took', () {
    final game = ChessGame.fromMoves('f2f3 e7e5 g2g4 d8h4'.split(' '));
    expect(statusOf(game), (
      headline: 'Black wins',
      detail: 'Checkmate in 2 moves',
    ));
  });

  test('a blocked piece is named', () {
    expect(
      statusOf(ChessGame(), blocked: ChessPieceType.queen).detail,
      'This queen can’t move right now',
    );
  });

  test('the main menu tells where the players left off', () {
    expect(
      gameSoFar(ChessGame.fromMoves(const ['e2e4'])),
      'Black to move, 1 move in',
    );
    expect(
      gameSoFar(ChessGame.fromMoves(const ['e2e4', 'e7e5', 'g1f3', 'b8c6'])),
      'White to move, 2 moves in',
    );
  });
}
