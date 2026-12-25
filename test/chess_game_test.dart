import 'dart:math';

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
    expect(
      game.move(sq(move.substring(0, 2)), sq(move.substring(2))),
      isTrue,
      reason: move,
    );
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
      for (final to in moves) {
        count += game.isPromotion(from, to) ? 4 : 1;
      }
      continue;
    }
    for (final to in moves) {
      for (final promoteTo
          in game.isPromotion(from, to)
              ? ChessGame.promotionChoices
              : const [null]) {
        final next = ChessGame.copy(game);
        expect(next.move(from, to, promoteTo: promoteTo), isTrue);
        count += perft(next, depth - 1);
      }
    }
  }
  return count;
}

void main() {
  group('move counts match published perft results', () {
    test('starting position', () {
      expect(
        [for (var depth = 1; depth <= 4; depth++) perft(ChessGame(), depth)],
        [20, 400, 8902, 197281],
      );
    });

    // Positions chosen to stress castling, en passant, promotion and pins.
    // https://www.chessprogramming.org/Perft_Results
    for (final (fen, counts) in [
      (
        'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1',
        [48, 2039, 97862],
      ),
      ('8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1', [14, 191, 2812, 43238]),
      (
        'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1',
        [6, 264, 9467],
      ),
      (
        'rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8',
        [44, 1486, 62379],
      ),
      (
        'r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10',
        [46, 2079, 89890],
      ),
    ]) {
      test(fen, () {
        final game = ChessGame.fromFen(fen);
        expect([
          for (var depth = 1; depth <= counts.length; depth++)
            perft(game, depth),
        ], counts);
      });
    }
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
      expect(
        movesFrom(ChessGame.fromFen('4k3/4r3/8/8/8/8/4N3/4K3 w'), 'e2'),
        isEmpty,
      );
    });

    test('double check can only be answered by moving the king', () {
      // Rook on e8 and knight on f3 both give check; Qxf3 is not enough.
      final game = ChessGame.fromFen('4r1k1/8/8/8/8/5n2/8/3QK3 w');
      expect(game.isCheck, isTrue);
      expect(movesFrom(game, 'd1'), isEmpty);
      expect(movesFrom(game, 'e1'), {'f1', 'f2'});
    });

    test('kings cannot stand next to each other', () {
      final game = ChessGame.fromFen('8/p7/8/3k4/8/3K4/8/8 w');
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

  group('castling', () {
    const open = 'r3k2r/8/8/8/8/8/8/R3K2R';

    test('moves the king two squares and the rook next to it', () {
      final game = ChessGame.fromFen('$open w KQkq');
      play(game, 'e1g1 e8c8');
      expect(game.pieceAt(sq('g1'))?.type, ChessPieceType.king);
      expect(game.pieceAt(sq('f1'))?.type, ChessPieceType.rook);
      expect(game.pieceAt(sq('h1')), isNull);
      expect(game.pieceAt(sq('c8'))?.type, ChessPieceType.king);
      expect(game.pieceAt(sq('d8'))?.type, ChessPieceType.rook);
      expect(game.pieceAt(sq('a8')), isNull);
    });

    /// Where the king on e1 can castle to after some moves.
    Set<String> castles(String fen, [String moves = '']) {
      final game = ChessGame.fromFen(fen);
      if (moves.isNotEmpty) play(game, moves);
      return movesFrom(game, 'e1').intersection({'c1', 'g1'});
    }

    test('is lost for good once the king or that rook moves', () {
      expect(castles('$open w KQkq'), {'c1', 'g1'});
      expect(castles('$open w KQkq', 'e1e2 a8b8 e2e1 b8a8'), isEmpty);
      expect(castles('$open w KQkq', 'h1h2 a8b8 h2h1 b8a8'), {'c1'});
    });

    test('is lost when the rook is captured, even if another replaces it', () {
      // The h8 rook takes h1, is retaken, and White's new rook is on h1.
      expect(
        castles(
          'r3k2r/8/8/8/8/6N1/8/R3K2R b KQkq',
          'h8h1 g3h1 a8b8 h1g3 b8a8 a1d1 a8b8 d1d2 b8a8 d2h2 a8b8 h2h1 b8a8',
        ),
        isEmpty,
      );
    });

    test('is not allowed out of, through or into check, or past a piece', () {
      expect(castles('4k3/8/8/8/8/8/4r3/R3K2R w KQ'), isEmpty);
      expect(castles('4kr2/8/8/8/8/8/8/R3K2R w KQ'), {'c1'});
      expect(castles('4k1r1/8/8/8/8/8/8/R3K2R w KQ'), {'c1'});
      expect(castles('4k3/8/8/8/8/8/8/RN2K1NR w KQ'), isEmpty);
    });

    test('is allowed when only the rook passes an attacked square', () {
      expect(castles('1r2k3/8/8/8/8/8/8/R3K2R w KQ'), {'c1', 'g1'});
    });
  });

  group('en passant', () {
    test('captures the pawn that jumped past', () {
      final game = ChessGame();
      play(game, 'e2e4 a7a6 e4e5 d7d5');
      expect(movesFrom(game, 'e5'), {'e6', 'd6'});
      play(game, 'e5d6');
      expect(game.pieceAt(sq('d5')), isNull);
      expect(game.pieceAt(sq('d6'))?.isWhite, isTrue);
      expect(game.capturedPieces(white: false), hasLength(1));
    });

    test('is only possible straight away', () {
      final game = ChessGame();
      play(game, 'e2e4 a7a6 e4e5 d7d5 h2h3 h7h6');
      expect(movesFrom(game, 'e5'), {'e6'});
    });

    test('is not allowed if removing both pawns exposes the king', () {
      final game = ChessGame.fromFen('4k3/8/8/K2pP2r/8/8/8/8 w - d6');
      expect(movesFrom(game, 'e5'), {'e6'});
    });

    test('can be the only escape from checkmate', () {
      final game = ChessGame.fromFen('8/8/5Q2/7k/5p2/7P/6P1/7K w');
      play(game, 'g2g4');
      expect(game.isCheck, isTrue);
      expect(game.status, GameStatus.playing);
      expect(movesFrom(game, 'f4'), {'g3'});
    });
  });

  group('promotion', () {
    test('turns the pawn into the chosen piece', () {
      for (final choice in ChessGame.promotionChoices) {
        final game = ChessGame.fromFen('1n2k3/P7/8/8/8/8/8/4K3 w');
        expect(game.isPromotion(sq('a7'), sq('b8')), isTrue);
        expect(game.move(sq('a7'), sq('b8'), promoteTo: choice), isTrue);
        expect(game.pieceAt(sq('b8'))?.type, choice);
        expect(game.pieceAt(sq('b8'))?.isWhite, isTrue);
        expect(game.capturedPieces(white: false), hasLength(1));
      }
    });

    test('needs a valid choice', () {
      final game = ChessGame.fromFen('4k3/P7/8/8/8/8/8/4K3 w');
      for (final choice in [null, ChessPieceType.king, ChessPieceType.pawn]) {
        expect(game.move(sq('a7'), sq('a8'), promoteTo: choice), isFalse);
      }
      expect(game.isWhiteTurn, isTrue);
      expect(game.pieceAt(sq('a7')), isNotNull);
    });

    test('can give checkmate', () {
      final game = ChessGame.fromFen('6k1/P4ppp/8/8/8/8/8/6K1 w');
      game.move(sq('a7'), sq('a8'), promoteTo: ChessPieceType.rook);
      expect(game.status, GameStatus.checkmate);
    });
  });

  group('draws', () {
    test('stalemate', () {
      final game = ChessGame();
      play(
        game,
        'e2e3 a7a5 d1h5 a8a6 h5a5 h7h5 h2h4 a6h6 a5c7 f7f6 c7d7 e8f7 d7b7 '
        'd8d3 b7b8 d3h7 b8c8 f7g6 c8e6',
      );
      expect(game.status, GameStatus.stalemate);
      expect(game.isCheck, isFalse);
    });

    test('insufficient material', () {
      for (final (placement, isDraw) in [
        ('4k3/8/8/8/8/8/8/4K3', true),
        ('4k3/8/8/8/8/8/8/4KN2', true),
        ('4k3/8/8/8/8/8/8/4KB2', true),
        // Bishops on squares of the same colour, then of opposite colours.
        ('2b1k3/8/8/8/8/8/8/4KB2', true),
        ('4kb2/8/8/8/8/8/8/4KB2', false),
        ('4kn2/8/8/8/8/8/8/4KB2', false),
        ('4k3/8/8/8/8/8/8/3NKN2', false),
        ('4k3/8/8/8/8/8/4P3/4K3', false),
        ('4k3/8/8/8/8/8/8/4K2R', false),
      ]) {
        expect(
          ChessGame.fromFen('$placement w').status,
          isDraw ? GameStatus.insufficientMaterial : GameStatus.playing,
          reason: placement,
        );
      }
    });

    test('the third occurrence of a position', () {
      final game = ChessGame();
      play(game, 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1');
      expect(game.status, GameStatus.playing);
      play(game, 'f6g8');
      expect(game.status, GameStatus.threefoldRepetition);
      expect(game.move(sq('e2'), sq('e4')), isFalse);
    });

    test('positions with different castling rights are different', () {
      // The first king move gives up castling, so the start does not count.
      final game = ChessGame.fromFen('r3k3/8/8/8/8/8/8/4K2R w Kq');
      play(game, 'e1e2 e8e7 e2e1 e7e8 e1e2 e8e7 e2e1 e7e8');
      expect(game.status, GameStatus.playing);
      play(game, 'e1e2');
      expect(game.status, GameStatus.playing);
    });

    test('50 moves each without a capture or pawn move', () {
      final game = ChessGame.fromFen('4k3/8/8/8/8/8/4P3/R3K3 w - - 98 80');
      play(game, 'a1a2');
      expect(game.status, GameStatus.playing);
      play(game, 'e8d8');
      expect(game.status, GameStatus.fiftyMoveRule);

      final reset = ChessGame.fromFen('4k3/8/8/8/8/8/4P3/R3K3 w - - 99 80');
      play(reset, 'e2e4 e8d8');
      expect(reset.status, GameStatus.playing);
    });

    test('checkmate on the last quiet move still wins', () {
      final game = ChessGame.fromFen('6k1/5ppp/8/8/8/8/8/R3K3 w - - 99 80');
      play(game, 'a1a8');
      expect(game.status, GameStatus.checkmate);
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
      List<ChessPieceType> captured({required bool white}) => [
        for (final p in game.capturedPieces(white: white)) p.type,
      ];
      expect(captured(white: true), [ChessPieceType.pawn]);
      expect(captured(white: false), [
        ChessPieceType.pawn,
        ChessPieceType.queen,
      ]);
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

  group('undo and saved moves', () {
    /// Everything that can be seen of a game.
    String describe(ChessGame game) => [
      for (var index = 0; index < 64; index++)
        () {
          final square = (row: index ~/ 8, column: index % 8);
          final piece = game.pieceAt(square);
          return '${piece?.isWhite} ${piece?.type} '
              '${game.legalMovesFrom(square).map(name)}';
        }(),
      for (final white in [true, false])
        game.capturedPieces(white: white).map((piece) => piece.type),
      game.isWhiteTurn,
      game.isCheck,
      game.status,
      game.moves.map((move) => move.notation),
    ].join('\n');

    test('every move of random games can be taken back and saved', () {
      final random = Random(1);
      final endings = <GameStatus>{};
      for (var i = 0; i < 25; i++) {
        var game = ChessGame();
        while (!game.isOver && game.moves.length < 150) {
          final moves = [
            for (var index = 0; index < 64; index++)
              for (final to in game.legalMovesFrom((
                row: index ~/ 8,
                column: index % 8,
              )))
                (from: (row: index ~/ 8, column: index % 8), to: to),
          ];
          final move = moves[random.nextInt(moves.length)];
          final before = describe(game);
          game.move(
            move.from,
            move.to,
            promoteTo: game.isPromotion(move.from, move.to)
                ? ChessGame.promotionChoices[random.nextInt(4)]
                : null,
          );
          final after = describe(game);
          expect(describe(game.beforeLastMove()), before);
          expect(describe(game), after, reason: 'undo changed the original');
        }
        endings.add(game.status);
        final saved = [for (final move in game.moves) move.notation];
        expect(describe(ChessGame.fromMoves(saved)), describe(game));
      }
      expect(endings, contains(GameStatus.checkmate));
    });

    test('undo remembers how often positions have occurred', () {
      var game = ChessGame();
      play(game, 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8');
      expect(game.status, GameStatus.threefoldRepetition);
      game = game.beforeLastMove();
      expect(game.status, GameStatus.playing);
      play(game, 'f6g8');
      expect(game.status, GameStatus.threefoldRepetition);
    });

    test('undo works from a custom position', () {
      final game = ChessGame.fromFen('4k3/P7/8/8/8/8/8/4K3 w - - 0 1');
      game.move(sq('a7'), sq('a8'), promoteTo: ChessPieceType.rook);
      expect(game.lastMove!.notation, 'a7a8r');
      final before = game.beforeLastMove();
      expect(before.pieceAt(sq('a7'))!.type, ChessPieceType.pawn);
      expect(before.beforeLastMove, throwsStateError);
    });

    test('fromMoves rejects moves that cannot be played', () {
      for (final moves in [
        ['e2e5'],
        ['e2e4', 'e2e4'],
        ['e9e4'],
        ['e2e4q5'],
        [''],
        [
          'a2a4',
          'b7b5',
          'a4b5',
          'a7a6',
          'b5a6',
          'c8b7',
          'a6b7',
          'h7h6',
          'b7a8',
        ],
      ]) {
        expect(
          () => ChessGame.fromMoves(moves),
          throwsFormatException,
          reason: '$moves',
        );
      }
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
      '4k3/8/8/8/8/8/8/4K3 w K',
      '4k3/8/8/8/8/8/8/4K2R w X',
      '4k3/8/8/8/8/8/4P3/4K3 w - e3',
      '4k3/8/8/8/8/8/4P3/4K3 w - z9',
      '4k3/8/8/8/8/8/4P3/4K3 w - - many',
    ]) {
      expect(() => ChessGame.fromFen(fen), throwsFormatException, reason: fen);
    }
  });
}
