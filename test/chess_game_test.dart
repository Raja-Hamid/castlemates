import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reads an algebraic square name, e.g. "e4".
BoardSquare sq(String name) => (
      row: 8 - int.parse(name[1]),
      column: name.codeUnitAt(0) - 'a'.codeUnitAt(0),
    );

String name(BoardSquare square) =>
    '${String.fromCharCode('a'.codeUnitAt(0) + square.column)}'
    '${8 - square.row}';

Set<String> movesFrom(ChessGame game, String from) =>
    game.legalMovesFrom(sq(from)).map(name).toSet();

/// Plays moves written as "e2e4 e7e5", failing on an illegal one.
void play(ChessGame game, String moves) {
  for (final move in moves.split(' ')) {
    expect(game.move(sq(move.substring(0, 2)), sq(move.substring(2))), isTrue,
        reason: move);
  }
}

/// Counts the positions reachable in exactly [depth] moves. Compared with
/// published numbers, this catches almost any move generation mistake.
int perft(ChessGame game, int depth) {
  var count = 0;
  for (var index = 0; index < 64; index++) {
    final from = (row: index ~/ 8, column: index % 8);
    final moves = game.legalMovesFrom(from);
    if (depth == 1) {
      count += moves.length;
      continue;
    }
    for (final to in moves) {
      count += perft(ChessGame.copy(game)..move(from, to), depth - 1);
    }
  }
  return count;
}

void main() {
  group('move counts match published perft results', () {
    test('starting position', () {
      expect(
          [for (var depth = 1; depth <= 4; depth++) perft(ChessGame(), depth)],
          [20, 400, 8902, 197281]);
    });

    test('middlegame position', () {
      final game = ChessGame.fromFen(
          'r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w');
      expect([for (var depth = 1; depth <= 3; depth++) perft(game, depth)],
          [46, 2079, 89890]);
    });
  });

  group('legal moves', () {
    test('a new game starts with White', () {
      final game = ChessGame();
      expect(game.isWhiteTurn, isTrue);
      expect(game.hasStarted, isFalse);
      expect(movesFrom(game, 'e2'), {'e3', 'e4'});
      expect(movesFrom(game, 'e7'), isEmpty);
      expect(movesFrom(game, 'e4'), isEmpty);
    });

    test('pawns are blocked ahead and capture diagonally', () {
      final game = ChessGame.fromFen('4k3/8/8/8/8/3ppp2/4P3/4K3 w');
      expect(movesFrom(game, 'e2'), {'d3', 'f3'});
    });

    test('a pawn cannot jump over a piece on its first move', () {
      final game = ChessGame.fromFen('4k3/8/8/8/4p3/8/4P3/4K3 w');
      expect(movesFrom(game, 'e2'), {'e3'});
    });

    test('a pinned piece may only move along the pin', () {
      final game = ChessGame.fromFen('4k3/4r3/8/8/8/8/4R3/4K3 w');
      expect(movesFrom(game, 'e2'), {'e3', 'e4', 'e5', 'e6', 'e7'});
      expect(movesFrom(ChessGame.fromFen('4k3/4r3/8/8/8/8/4N3/4K3 w'), 'e2'),
          isEmpty);
    });

    test('double check can only be answered by moving the king', () {
      // Rook on e8 and knight on f3 both give check; Qxf3 is not enough.
      final game = ChessGame.fromFen('4r1k1/8/8/8/8/5n2/8/3QK3 w');
      expect(game.isCheck, isTrue);
      expect(movesFrom(game, 'd1'), isEmpty);
      expect(movesFrom(game, 'e1'), {'f1', 'f2'});
    });

    test('kings cannot stand next to each other', () {
      final game = ChessGame.fromFen('8/8/8/3k4/8/3K4/8/8 w');
      expect(movesFrom(game, 'd3'), {'c3', 'e3', 'c2', 'd2', 'e2'});
    });

    test('an illegal move changes nothing', () {
      final game = ChessGame();
      expect(game.move(sq('e2'), sq('e5')), isFalse);
      expect(game.move(sq('e7'), sq('e5')), isFalse);
      expect(game.move(sq('e4'), sq('e5')), isFalse);
      expect(game.isWhiteTurn, isTrue);
      expect(game.hasStarted, isFalse);
      expect(perft(game, 1), 20);
    });
  });

  group('game state', () {
    test('check is reported and cleared', () {
      final game = ChessGame();
      play(game, 'e2e4 d7d5 f1b5');
      expect(game.isCheck, isTrue);
      expect(game.isOver, isFalse);
      play(game, 'c7c6');
      expect(game.isCheck, isFalse);
    });

    test('checkmate ends the game', () {
      for (final (moves, whiteToMove) in [
        ('e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7', false),
        ('f2f3 e7e5 g2g4 d8h4', true),
      ]) {
        final game = ChessGame();
        play(game, moves);
        expect(game.status, GameStatus.checkmate);
        expect(game.isWhiteTurn, whiteToMove);
        expect(perft(game, 1), 0);
      }
    });

    test('captured pieces are listed by their own colour, in order', () {
      final game = ChessGame();
      play(game, 'e2e4 d7d5 e4d5 d8d5 b1c3 a7a6 c3d5');
      List<ChessPieceType> captured({required bool white}) =>
          [for (final p in game.capturedPieces(white: white)) p.type];
      expect(captured(white: true), [ChessPieceType.pawn]);
      expect(
          captured(white: false), [ChessPieceType.pawn, ChessPieceType.queen]);
    });

    test('a copy is independent', () {
      final game = ChessGame();
      final copy = ChessGame.copy(game);
      play(copy, 'e2e4 d7d5 e4d5');
      expect(game.pieceAt(sq('e2')), isNotNull);
      expect(game.isWhiteTurn, isTrue);
      expect(game.capturedPieces(white: false), isEmpty);
    });
  });

  test('fromFen rejects malformed positions', () {
    for (final fen in [
      '',
      '4k3/8/8/8/8/8/8/4K3',
      '4k3/8/8/8/8/8/8/4K3 x',
      '4k3/8/8/8/8/8/4K3 w',
      '4k3/8/8/8/8/8/9/4K3 w',
      '4k3/8/8/8/8/8/8/4X3 w',
      '4k3/8/8/8/8/8/8/8 w',
    ]) {
      expect(() => ChessGame.fromFen(fen), throwsFormatException, reason: fen);
    }
  });
}
