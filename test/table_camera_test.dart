import 'package:chess/game/chess_game.dart';
import 'package:chess/scene/landscape.dart';
import 'package:chess/scene/table_camera.dart';
import 'package:chess/scene/table_scene.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  for (final (size, insets) in [
    (const Size(320, 568), const EdgeInsets.fromLTRB(10, 32, 10, 158)),
    (const Size(402, 874), const EdgeInsets.fromLTRB(10, 74, 10, 192)),
    (const Size(844, 390), const EdgeInsets.fromLTRB(59, 8, 350, 29)),
    (const Size(820, 1180), const EdgeInsets.fromLTRB(10, 32, 10, 158)),
    (const Size(1440, 900), const EdgeInsets.fromLTRB(12, 8, 340, 8)),
  ]) {
    for (final (chair, turn) in [('white', 0.0), ('black', 1.0)]) {
      test('$size from $chair: every square is seen and tapped', () {
        final camera = TableCamera(size: size, insets: insets)..turn = turn;
        final room = insets.deflateRect(Offset.zero & size).inflate(2);
        final squares = camera.squareRects().toList();
        expect(squares, hasLength(64));

        for (final (square, rect) in squares) {
          expect(room.contains(rect.topLeft), isTrue, reason: '$square');
          expect(room.contains(rect.bottomRight), isTrue, reason: '$square');
          expect(
            TableScene.squareAt(
              camera.rayThrough(rect.center),
              ChessGame(),
              const [],
            ),
            square,
          );
        }

        // The player's own side is nearest, with their left on the left.
        final rects = {for (final (s, r) in squares) s: r.center};
        final near = rects[(row: turn == 0 ? 7 : 0, column: 0)]!;
        final far = rects[(row: turn == 0 ? 0 : 7, column: 0)]!;
        expect(near.dy, greaterThan(far.dy));
        final right = rects[(row: 7, column: turn == 0 ? 7 : 0)]!;
        final left = rects[(row: 7, column: turn == 0 ? 0 : 7)]!;
        expect(right.dx, greaterThan(left.dx));
      });
    }
  }

  test('a tap on the body of a piece means that piece', () {
    final camera = TableCamera(
      size: const Size(402, 874),
      insets: const EdgeInsets.fromLTRB(10, 74, 10, 192),
    );
    final game = ChessGame.fromMoves(const ['e2e4', 'e7e5']);
    BoardSquare? tapped(
      vm.Vector3 point, [
      List<BoardSquare> moves = const [],
    ]) {
      final seen = camera.project(point)!;
      return TableScene.squareAt(camera.rayThrough(seen), game, moves);
    }

    const pawn = (row: 6, column: 3);
    expect(tapped(squareCentre(pawn, height: 0.6)), pawn);

    // The king's head covers the empty square behind it, which wins once the
    // selected piece can go there.
    const king = (row: 7, column: 4), behind = (row: 6, column: 4);
    final head = squareCentre(king, height: 1.3);
    expect(tapped(squareCentre(king, height: 0.8)), king);
    expect(tapped(head), king);
    expect(tapped(head, const [behind]), behind);
  });

  test('the ground is level around the board', () {
    for (var x = -4.5; x <= 4.5; x += 0.5) {
      for (var z = -5.7; z <= 5.7; z += 0.5) {
        expect(groundAt(x, z), closeTo(-0.62, 0.001));
      }
    }
  });

  for (final (size, insets) in [
    (const Size(320, 568), const EdgeInsets.fromLTRB(22, 250, 22, 114)),
    (const Size(402, 874), const EdgeInsets.fromLTRB(22, 385, 22, 209)),
    (const Size(874, 402), const EdgeInsets.fromLTRB(86, 161, 401, 29)),
    (const Size(1440, 900), const EdgeInsets.fromLTRB(24, 360, 364, 8)),
  ]) {
    test('$size: no hill hides the board from the main menu', () {
      final camera = TableCamera(
        pitch: TableCamera.menu,
        size: size,
        insets: insets,
      );
      for (final turn in [-0.08, 0.03]) {
        camera.turn = turn;
        for (final x in [-4.2, 0.0, 4.2]) {
          for (final z in [-4.2, 4.2]) {
            final corner = vm.Vector3(x, 0, z);
            final eye = camera.rayThrough(camera.project(corner)!).origin;
            for (var t = 0.0; t < 0.99; t += 0.01) {
              final point = eye + (corner - eye) * t;
              expect(point.y, greaterThan(groundAt(point.x, point.z)));
            }
          }
        }
      }
    });
  }
}
