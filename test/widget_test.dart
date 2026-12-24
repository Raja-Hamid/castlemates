import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/main.dart';
import 'package:chess/ui/widgets/square.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

/// Finds a square by its algebraic name, e.g. "e4".
Finder square(String name) {
  final column = name.codeUnitAt(0) - 'a'.codeUnitAt(0);
  final row = 8 - int.parse(name[1]);
  return find.byType(Square).at(row * 8 + column);
}

Square squareWidget(WidgetTester tester, String name) =>
    tester.widget<Square>(square(name));

/// Plays moves written as "e2e4 e7e5".
Future<void> play(WidgetTester tester, String moves) async {
  for (final move in moves.split(' ')) {
    await tester.tap(square(move.substring(0, 2)));
    await tester.pump();
    await tester.tap(square(move.substring(2)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> startApp(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  FakeViewPadding padding = FakeViewPadding.zero,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = padding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(const MyApp());
  await tester.pumpAndSettle();
}

const whiteWins = 'e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7';
const blackWins = 'f2f3 e7e5 g2g4 d8h4';

void main() {
  testWidgets('launches into a playable game', (tester) async {
    await startApp(tester);
    expect(find.byType(Square), findsNWidgets(64));
    expect(find.text('White to move'), findsOneWidget);

    await play(tester, 'e2e4');
    expect(squareWidget(tester, 'e2').piece, isNull);
    expect(squareWidget(tester, 'e4').piece, isNotNull);
    expect(find.text('Black to move'), findsOneWidget);
  });

  testWidgets('status shows check and clears it', (tester) async {
    await startApp(tester);
    await play(tester, 'e2e4 d7d5 f1b5');
    expect(find.text('Black to move (check)'), findsOneWidget);
    await play(tester, 'c7c6');
    expect(find.text('White to move'), findsOneWidget);
  });

  for (final (winner, moves) in [('White', whiteWins), ('Black', blackWins)]) {
    testWidgets('Play Again after $winner wins starts with White', (
      tester,
    ) async {
      await startApp(tester);
      await play(tester, moves);
      expect(find.text('$winner wins'), findsOneWidget);

      await tester.tap(find.text('Play Again'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('White to move'), findsOneWidget);

      await play(tester, 'e2e4');
      expect(squareWidget(tester, 'e4').piece!.isWhite, isTrue);
    });
  }

  testWidgets('can restart after dismissing the checkmate dialog', (
    tester,
  ) async {
    await startApp(tester);
    await play(tester, whiteWins);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Checkmate: White wins'), findsOneWidget);

    await tester.tap(find.text('New Game'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('White to move'), findsOneWidget);
    expect(squareWidget(tester, 'd1').piece, isNotNull);
  });

  testWidgets('New Game asks before discarding a game in progress', (
    tester,
  ) async {
    await startApp(tester);
    await play(tester, 'e2e4');
    await tester.tap(square('d7'));
    await tester.pump();

    await tester.tap(find.text('New Game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(squareWidget(tester, 'e4').piece, isNotNull);
    expect(find.text('Black to move'), findsOneWidget);

    await tester.tap(find.text('New Game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start New Game'));
    await tester.pumpAndSettle();
    expect(squareWidget(tester, 'e4').piece, isNull);
    expect(squareWidget(tester, 'd7').isSelected, isFalse);
    expect(squareWidget(tester, 'd6').isValidMove, isFalse);
    expect(find.text('White to move'), findsOneWidget);
  });

  const advancePawn = 'a2a4 b7b5 a4b5 a7a6 b5a6 c8b7 a6b7 h7h6';

  testWidgets('a pawn is promoted to the piece the player picks', (
    tester,
  ) async {
    await startApp(tester);
    await play(tester, advancePawn);
    await play(tester, 'b7a8');
    expect(find.text('Promote pawn to'), findsOneWidget);

    await tester.tap(find.byTooltip('Knight'));
    await tester.pumpAndSettle();
    expect(squareWidget(tester, 'a8').piece!.type, ChessPieceType.knight);
    expect(squareWidget(tester, 'a8').piece!.isWhite, isTrue);
    expect(find.text('Black to move'), findsOneWidget);
  });

  testWidgets('closing the promotion dialog cancels the move', (tester) async {
    await startApp(tester);
    await play(tester, advancePawn);
    await play(tester, 'b7a8');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(squareWidget(tester, 'b7').piece!.type, ChessPieceType.pawn);
    expect(squareWidget(tester, 'b7').isSelected, isTrue);
    expect(find.text('White to move'), findsOneWidget);
  });

  testWidgets('every promotion choice fits a small screen with large text', (
    tester,
  ) async {
    await startApp(tester, size: const Size(320, 568), textScale: 3);
    await play(tester, advancePawn);
    await play(tester, 'b7a8');
    for (final piece in ['Queen', 'Rook', 'Bishop', 'Knight']) {
      expect(find.byTooltip(piece).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('castling moves both pieces', (tester) async {
    await startApp(tester);
    await play(tester, 'e2e4 e7e5 g1f3 b8c6 f1c4 f8c5 e1g1');
    expect(squareWidget(tester, 'g1').piece!.type, ChessPieceType.king);
    expect(squareWidget(tester, 'f1').piece!.type, ChessPieceType.rook);
    expect(squareWidget(tester, 'h1').piece, isNull);
  });

  testWidgets('a draw is announced and can be followed by a new game', (
    tester,
  ) async {
    await startApp(tester);
    await play(tester, 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8');
    expect(find.text("It's a draw"), findsOneWidget);
    expect(find.text('Draw: threefold repetition'), findsOneWidget);
    await tester.tap(find.text('Play Again'));
    await tester.pumpAndSettle();
    expect(find.text('White to move'), findsOneWidget);
  });

  test('both sides stand out on everything a piece can stand on', () {
    double contrast(Color a, Color b) {
      final light = max(a.computeLuminance(), b.computeLuminance());
      final dark = min(a.computeLuminance(), b.computeLuminance());
      return (light + 0.05) / (dark + 0.05);
    }

    for (final color in [
      CustomColors.backgroundColor,
      CustomColors.lightSquare,
      CustomColors.darkSquare,
      CustomColors.selectedSquare,
      CustomColors.checkedKing,
    ]) {
      expect(contrast(Colors.white, color), greaterThanOrEqualTo(3));
      expect(contrast(Colors.black, color), greaterThanOrEqualTo(3));
    }
  });

  for (final (corner, position) in [
    ('top left', (Rect r) => r.topLeft + const Offset(1, 1)),
    ('bottom right', (Rect r) => r.bottomRight - const Offset(1, 1)),
  ]) {
    testWidgets('a legal move can be tapped at its $corner corner', (
      tester,
    ) async {
      await startApp(tester);
      for (final (from, to) in [('e2', 'e4'), ('d7', 'd5'), ('e4', 'd5')]) {
        await tester.tap(square(from));
        await tester.pump();
        await tester.tapAt(position(tester.getRect(square(to))));
        await tester.pump();
        expect(squareWidget(tester, from).piece, isNull, reason: '$from$to');
      }
    });
  }

  testWidgets('pieces scale with the board', (tester) async {
    for (final size in [const Size(320, 568), const Size(1440, 900)]) {
      await startApp(tester, size: size);
      // The king is drawn at full size, so its picture fills the box.
      final king = find.descendant(
        of: square('e1'),
        matching: find.byType(SvgPicture),
      );
      expect(
        tester.getSize(king).height / tester.getSize(square('e1')).height,
        closeTo(0.76, 0.01),
      );
    }
  });

  testWidgets('the king in check is marked until the check is answered', (
    tester,
  ) async {
    await startApp(tester);
    List<String> marked() => [
      for (final s in tester.widgetList<Square>(find.byType(Square)))
        if (s.isCheckedKing) s.name,
    ];
    await play(tester, 'e2e4 d7d5 f1b5');
    expect(marked(), ['e8']);
    await play(tester, 'c7c6');
    expect(marked(), isEmpty);
  });

  testWidgets('squares and status are described to screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await startApp(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    expect(
      tester.getSemantics(find.text('White to move')),
      isSemantics(label: 'White to move', isLiveRegion: true),
    );

    await play(tester, 'e2e4 d7d5');
    await tester.tap(square('e4'));
    await tester.pump();
    for (final (name, label) in [
      ('e4', 'e4, white pawn'),
      ('e5', 'e5, empty, can move here'),
      ('d5', 'd5, black pawn, can be captured'),
      ('e8', 'e8, black king'),
    ]) {
      expect(
        tester.getSemantics(square(name)),
        isSemantics(
          label: label,
          isButton: true,
          hasTapAction: true,
          isSelected: name == 'e4',
        ),
      );
    }

    // Play a move the way a screen reader does.
    tester.semantics.tap(find.semantics.byLabel('e5, empty, can move here'));
    await tester.pump();
    expect(squareWidget(tester, 'e5').piece, isNotNull);
    semantics.dispose();
  });

  testWidgets('rotating keeps the game', (tester) async {
    await startApp(tester);
    await play(tester, 'e2e4');
    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    expect(squareWidget(tester, 'e4').piece, isNotNull);
    expect(find.text('Black to move'), findsOneWidget);
  });

  const statusAndNavBar = FakeViewPadding(top: 24, bottom: 48);
  for (final (size, padding, textScale) in [
    (const Size(320, 568), const FakeViewPadding(top: 20), 1.0),
    (const Size(360, 640), statusAndNavBar, 1.0),
    (const Size(360, 640), statusAndNavBar, 2.0),
    (const Size(375, 667), const FakeViewPadding(top: 20), 3.0),
    (const Size(390, 844), const FakeViewPadding(top: 47, bottom: 34), 1.0),
    (const Size(568, 320), FakeViewPadding.zero, 1.0),
    (const Size(568, 320), FakeViewPadding.zero, 3.0),
    (const Size(320, 568), const FakeViewPadding(top: 20), 3.0),
    (const Size(844, 390), const FakeViewPadding(left: 47, right: 47), 1.0),
    (const Size(844, 390), FakeViewPadding.zero, 2.0),
    (const Size(673, 841), FakeViewPadding.zero, 1.0),
    (const Size(800, 600), FakeViewPadding.zero, 1.0),
    (const Size(820, 1180), FakeViewPadding.zero, 1.0),
    (const Size(1024, 1024), FakeViewPadding.zero, 1.0),
    (const Size(1440, 900), FakeViewPadding.zero, 1.0),
  ]) {
    testWidgets('whole board is visible at ${size.width}x${size.height}, '
        'text x$textScale', (tester) async {
      await startApp(
        tester,
        size: size,
        padding: padding,
        textScale: textScale,
      );
      final safeArea = Rect.fromLTRB(
        padding.left,
        padding.top,
        size.width - padding.right,
        size.height - padding.bottom,
      ).inflate(0.01);
      final board = tester
          .getRect(
            find.ancestor(
              of: find.byType(Square).first,
              matching: find.byType(GridView),
            ),
          )
          .inflate(0.01);

      expect(find.byType(Square), findsNWidgets(64));
      for (var i = 0; i < 64; i++) {
        final finder = find.byType(Square).at(i);
        final rect = tester.getRect(finder);
        for (final area in [safeArea, board]) {
          expect(area.contains(rect.topLeft), isTrue);
          expect(area.contains(rect.bottomRight), isTrue);
        }
        expect(finder.hitTestable(), findsOneWidget);
      }
      expect(find.text('New Game').hitTestable(), findsOneWidget);

      // The longest status texts must fit as well.
      await play(tester, whiteWins);
      await tester.tapAt(const Offset(1, 1));
      await tester.pumpAndSettle();
      expect(find.text('Checkmate: White wins'), findsOneWidget);
      expect(square('a1').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
