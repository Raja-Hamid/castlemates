import 'dart:async';
import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/main.dart';
import 'package:chess/storage/saved_game.dart';
import 'package:chess/storage/settings.dart';
import 'package:chess/scene/table_scene.dart';
import 'package:chess/sound/table_sounds.dart';
import 'package:chess/ui/widgets/board_view.dart';
import 'package:chess/ui/widgets/main_menu.dart';
import 'package:chess/ui/widgets/piece_icon.dart';
import 'package:chess/ui/widgets/square.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Finds a square by its algebraic name, e.g. "e4".
Finder square(String name) {
  final column = name.codeUnitAt(0) - 'a'.codeUnitAt(0);
  final row = 8 - int.parse(name[1]);
  return find.byType(Square).at(row * 8 + column);
}

/// The symbol drawn on a square of the flat board.
PieceIcon? iconOn(WidgetTester tester, String name) => find
    .byType(PieceIcon)
    .evaluate()
    .map((element) => element.widget as PieceIcon)
    .where(
      (icon) => tester
          .getRect(square(name))
          .contains(tester.getCenter(find.byWidget(icon))),
    )
    .firstOrNull;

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
  bool stayInMenu = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = padding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await restartApp(tester, stayInMenu: stayInMenu);
}

/// From the main menu to the game that is on the board.
Future<void> enterGame(WidgetTester tester) async {
  final button = find.descendant(
    of: find.byType(MainMenu),
    matching: find.textContaining(RegExp(r'^(Play|Continue|Last game)$')),
  );
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Closes the app and opens it again, as [main] does.
Future<void> restartApp(WidgetTester tester, {bool stayInMenu = false}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MyApp(game: await SavedGame().load(), settings: await Settings.load()),
  );
  await tester.pumpAndSettle();
  if (!stayInMenu) await enterGame(tester);
}

Future<void> undo(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Undo'));
  await tester.pumpAndSettle();
}

Future<void> openMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Menu'));
  await tester.pumpAndSettle();
}

List<String> lastMoveSquares(WidgetTester tester) => [
  for (final s in tester.widgetList<Square>(find.byType(Square)))
    if (s.isLastMove) s.name,
];

const whiteWins = 'e2e4 e7e5 f1c4 b8c6 d1h5 g8f6 h5f7';
const blackWins = 'f2f3 e7e5 g2g4 d8h4';

final heard = <TableSound>[];

class _Listener extends TableSounds {
  @override
  Future<void> load() async {}

  @override
  Future<void> play(TableSound sound) async => heard.add(sound);
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    // Tests cannot draw in 3D, so they play on the flat board.
    heard.clear();
    BoardView.createSounds = _Listener.new;
    BoardView.loadScene = () async => throw UnsupportedError('no GPU');
  });

  testWidgets('undo takes back one move at a time', (tester) async {
    await startApp(tester);
    await undo(tester);
    expect(find.text('White to move'), findsOneWidget);

    await play(tester, 'e2e4 d7d5 e4d5');
    await tester.tap(square('d8'));
    await tester.pump();
    await undo(tester);
    expect(squareWidget(tester, 'e4').piece!.isWhite, isTrue);
    expect(squareWidget(tester, 'd5').piece!.isWhite, isFalse);
    expect(squareWidget(tester, 'd8').isSelected, isFalse);
    expect(find.text('White to move'), findsOneWidget);

    await undo(tester);
    await undo(tester);
    expect(squareWidget(tester, 'e2').piece, isNotNull);
    expect(lastMoveSquares(tester), isEmpty);
    final button = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.undo_rounded),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('checkmate can be undone and played on', (tester) async {
    await startApp(tester);
    await play(tester, whiteWins);
    await undo(tester);
    expect(find.text('White to move'), findsOneWidget);
    await play(tester, 'h5e5');
    expect(find.text('Check! White’s queen took a pawn on e5'), findsOneWidget);
  });

  testWidgets('the squares of the last move are highlighted', (tester) async {
    await startApp(tester);
    expect(lastMoveSquares(tester), isEmpty);
    await play(tester, 'e2e4');
    expect(lastMoveSquares(tester), ['e4', 'e2']);
    await play(tester, 'd7d5');
    expect(lastMoveSquares(tester), ['d7', 'd5']);
    await undo(tester);
    expect(lastMoveSquares(tester), ['e4', 'e2']);
  });

  testWidgets('the game continues after the app is closed', (tester) async {
    await startApp(tester);
    await play(tester, 'e2e4 d7d5 e4d5');
    await restartApp(tester);
    expect(find.text('Black to move'), findsOneWidget);
    expect(squareWidget(tester, 'd5').piece!.isWhite, isTrue);
    expect(lastMoveSquares(tester), ['d5', 'e4']);

    await undo(tester);
    await restartApp(tester);
    expect(squareWidget(tester, 'd5').piece!.isWhite, isFalse);
    expect(find.text('White to move'), findsOneWidget);
  });

  testWidgets('a new game replaces the saved one', (tester) async {
    await startApp(tester);
    await play(tester, whiteWins);
    await restartApp(tester);
    expect(find.text('White wins'), findsOneWidget);
    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();
    await restartApp(tester);
    expect(find.text('White to move'), findsOneWidget);
    expect(squareWidget(tester, 'd1').piece, isNotNull);
  });

  testWidgets('a damaged save or missing storage starts a new game', (
    tester,
  ) async {
    await SharedPreferencesAsync().setStringList('moves', ['e2e4', 'e2e4']);
    await startApp(tester);
    expect(find.text('White to move'), findsOneWidget);
    expect(squareWidget(tester, 'e2').piece, isNotNull);

    SharedPreferencesAsyncPlatform.instance = null;
    await restartApp(tester);
    await play(tester, 'e2e4');
    expect(find.text('Black to move'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
    expect(find.text('Check! White’s bishop moved to b5'), findsOneWidget);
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
      final count = (moves.split(' ').length + 1) ~/ 2;
      expect(find.text('Checkmate in $count moves'), findsOneWidget);

      await tester.tap(find.text('Play again'));
      await tester.pumpAndSettle();
      expect(find.text('White to move'), findsOneWidget);

      await play(tester, 'e2e4');
      expect(squareWidget(tester, 'e4').piece!.isWhite, isTrue);
    });
  }

  testWidgets('a new game asks before discarding a game in progress', (
    tester,
  ) async {
    await startApp(tester);
    await play(tester, 'e2e4');
    await tester.tap(square('d7'));
    await tester.pump();

    await openMenu(tester);
    await tester.tap(find.text('New game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep playing'));
    await tester.pumpAndSettle();
    expect(squareWidget(tester, 'e4').piece, isNotNull);
    expect(find.text('Black to move'), findsOneWidget);

    await openMenu(tester);
    await tester.tap(find.text('New game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new game'));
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
    expect(find.text('Your pawn becomes a'), findsOneWidget);

    await tester.tap(find.text('Knight'));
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
      expect(find.text(piece).hitTestable(), findsOneWidget);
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
    expect(find.text("It’s a draw"), findsOneWidget);
    expect(find.text('The same position came up three times'), findsOneWidget);
    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();
    expect(find.text('White to move'), findsOneWidget);
  });

  test('both sides stand out on everything a piece can stand on', () {
    double contrast(Color a, Color b) {
      final light = max(a.computeLuminance(), b.computeLuminance());
      final dark = min(a.computeLuminance(), b.computeLuminance());
      return (light + 0.05) / (dark + 0.05);
    }

    for (final isLight in [true, false]) {
      for (final color in [
        CustomColors.tile(isLight: isLight),
        CustomColors.tile(isLight: isLight, isLastMove: true),
        CustomColors.tile(isLight: isLight, isSelected: true),
        CustomColors.tile(isLight: isLight, isCheckedKing: true),
      ]) {
        final cream = contrast(CustomColors.cream, color);
        final dark = contrast(CustomColors.darkGlaze, color);
        // In 3D the pieces also have light, shade and shadows to stand out.
        expect(min(cream, dark), greaterThanOrEqualTo(1.5), reason: '$color');
        expect(max(cream, dark), greaterThanOrEqualTo(3), reason: '$color');
      }
    }
    for (final isLight in [true, false]) {
      final tile = CustomColors.tile(isLight: isLight, isFlat: true);
      for (final piece in [CustomColors.cream, CustomColors.darkGlaze]) {
        expect(contrast(piece, tile), greaterThanOrEqualTo(2.5));
      }
    }
    for (final isWhites in [true, false]) {
      // The status is set in large type, which needs 3:1.
      final room = CustomColors.room(isWhites: isWhites);
      expect(contrast(CustomColors.cream, room), greaterThanOrEqualTo(3));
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
        of: find.byWidget(iconOn(tester, 'e1')!),
        matching: find.byType(SvgPicture),
      );
      expect(
        tester.getSize(king).height / tester.getSize(square('e1')).height,
        closeTo(0.72, 0.03),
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
      isSemantics(
        label: 'White to move. Tap a piece to see where it can go',
        isLiveRegion: true,
      ),
    );

    await play(tester, 'e2e4 d7d5');
    await tester.tap(square('e4'));
    await tester.pump();
    for (final (name, label) in [
      ('e4', 'e4, white pawn'),
      ('e5', 'e5, empty, can move here'),
      ('d5', 'd5, black pawn, last moved, can be captured'),
      ('d7', 'd7, empty, last move from here'),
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
      expect(find.byType(Square), findsNWidgets(64));
      for (var i = 0; i < 64; i++) {
        final finder = find.byType(Square).at(i);
        final rect = tester.getRect(finder);
        expect(safeArea.contains(rect.topLeft), isTrue);
        expect(safeArea.contains(rect.bottomRight), isTrue);
        expect(finder.hitTestable(), findsOneWidget);
      }
      expect(find.byTooltip('Menu').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Undo').hitTestable(), findsOneWidget);

      // The longest status texts must fit as well.
      await play(tester, whiteWins);
      expect(find.text('White wins'), findsOneWidget);
      expect(square('a1').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('checkmate shows the beaten king in the colour of the winner', (
    tester,
  ) async {
    await startApp(tester);
    await play(tester, blackWins);
    expect(
      tester.getCenter(square('e1')).dy,
      greaterThan(tester.getCenter(square('e8')).dy),
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      CustomColors.aubergine,
    );
  });

  testWidgets('every change is heard, unless sounds are off', (tester) async {
    await startApp(tester);
    expect(heard, isEmpty);
    await play(tester, 'e2e4 d7d5 e4d5 d8d5 b1c3');
    expect(heard, [
      TableSound.landLight,
      TableSound.landLight,
      TableSound.capture,
      TableSound.capture,
      TableSound.landMedium,
    ]);

    // Selecting, or changing how the board is seen, makes no sound.
    heard.clear();
    await tester.tap(square('d5'));
    await openMenu(tester);
    await tester.tap(find.text('Turn the board to each player'));
    await tester.pumpAndSettle();
    expect(heard, isEmpty);

    await tester.tap(find.text('Sounds'));
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await undo(tester);
    expect(heard, isEmpty);

    // The choice is remembered.
    await restartApp(tester);
    await undo(tester);
    expect(heard, isEmpty);
  });

  testWidgets('undo is heard as the piece that goes back', (tester) async {
    await startApp(tester);
    await play(tester, 'e2e4 e7e5 d1h5');
    heard.clear();
    await undo(tester);
    expect(heard, [TableSound.landHeavy]);
  });

  testWidgets('a new game is silent if no piece moves', (tester) async {
    await startApp(tester);
    await openMenu(tester);
    await tester.tap(find.text('New game'));
    await tester.pumpAndSettle();
    expect(heard, isEmpty);
  });

  testWidgets('checkmate is heard as the king falling', (tester) async {
    await startApp(tester);
    await play(tester, blackWins);
    expect(heard.last, TableSound.topple);
    expect(heard.where((sound) => sound == TableSound.topple), hasLength(1));
  });

  testWidgets('the symbols follow the game, wherever the board has turned', (
    tester,
  ) async {
    void expectSymbols() {
      for (var i = 0; i < 64; i++) {
        final name = (row: i ~/ 8, column: i % 8).name;
        final piece = squareWidget(tester, name).piece;
        final icon = iconOn(tester, name)?.piece;
        expect(
          (icon?.type, icon?.isWhite),
          (piece?.type, piece?.isWhite),
          reason: name,
        );
      }
    }

    await startApp(tester);
    // Capture, castling, en passant and promotion, then all of it undone.
    const moves =
        'e2e4 a7a5 e4e5 d7d5 e5d6 g8f6 d6c7 e7e6 g1f3 f8e7 f1e2 e8g8 '
        'e1g1 a5a4';
    for (final move in moves.split(' ')) {
      await play(tester, move);
      expectSymbols();
    }
    await play(tester, 'c7d8');
    await tester.tap(find.text('Queen'));
    await tester.pumpAndSettle();
    expectSymbols();
    for (var i = 0; i < 15; i++) {
      await undo(tester);
      expectSymbols();
    }
  });

  testWidgets('a piece slides to its square and the board then turns', (
    tester,
  ) async {
    await startApp(tester);
    final start = tester.getCenter(square('e2'));
    final goal = tester.getCenter(square('e4'));
    await tester.tap(square('e2'));
    await tester.pump();
    await tester.tap(square('e4'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 144));
    final pawns = find
        .byType(PieceIcon)
        .evaluate()
        .map((e) => tester.getCenter(find.byWidget(e.widget)));
    expect(
      pawns.where(
        (p) =>
            (p.dx - start.dx).abs() < 1 &&
            p.dy < start.dy - 10 &&
            p.dy > goal.dy + 10,
      ),
      isNotEmpty,
    );
    expect(heard, isEmpty);
    await tester.pumpAndSettle();
    expect(heard, [TableSound.landLight]);
    expect(tester.getCenter(square('e4')).dy, isNot(closeTo(goal.dy, 1)));
  });

  testWidgets('a piece that cannot move says so', (tester) async {
    await startApp(tester);
    await tester.tap(square('a1'));
    await tester.pumpAndSettle();
    expect(find.text('This rook can’t move right now'), findsOneWidget);

    // A tap elsewhere lets go of the piece.
    await tester.tap(square('e5'));
    await tester.pumpAndSettle();
    expect(squareWidget(tester, 'a1').isSelected, isFalse);
    expect(find.text('Tap a piece to see where it can go'), findsOneWidget);

    await play(tester, 'e2e4 d7d5 f1b5');
    await tester.tap(square('a8'));
    await tester.pumpAndSettle();
    expect(find.text('This rook can’t stop the check'), findsOneWidget);
  });

  testWidgets('the board cannot be chosen if there is no 3D', (tester) async {
    await startApp(tester);
    await openMenu(tester);
    expect(find.text('Sounds'), findsOneWidget);
    expect(find.text('3D board'), findsNothing);
    expect(find.text('Flat board'), findsNothing);
  });

  testWidgets('the second tap of a double tap does nothing', (tester) async {
    Future<void> doubleTap(Offset at) async {
      await tester.tapAt(at);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
    }

    await startApp(tester);
    await play(tester, advancePawn);
    await play(tester, 'b7a8');
    // The tile lies over the buttons.
    final knight = tester.getRect(
      find.ancestor(of: find.text('Knight'), matching: find.byType(InkWell)),
    );
    final undoButton = tester.getRect(find.byTooltip('Undo'));
    expect(knight.overlaps(undoButton), isTrue);
    await doubleTap(knight.intersect(undoButton).center);
    expect(squareWidget(tester, 'a8').piece!.type, ChessPieceType.knight);

    await openMenu(tester);
    await doubleTap(tester.getCenter(find.text('New game')));
    expect(find.text('Start a new game?'), findsOneWidget);
  });

  for (final size in [const Size(390, 844), const Size(844, 390)]) {
    testWidgets('undo right after the end is not taken for a new game, at '
        '${size.width}x${size.height}', (tester) async {
      await startApp(tester, size: size);
      await play(tester, 'f2f3 e7e5 g2g4');
      final undoButton = tester.getCenter(find.byTooltip('Undo'));
      await tester.tap(square('d8'));
      await tester.pump();
      await tester.tap(square('h4'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tapAt(tester.getCenter(find.text('Play again')));
      await tester.pump();
      expect(squareWidget(tester, 'h4').piece, isNotNull);
      await tester.tapAt(undoButton);
      await tester.pumpAndSettle();
      expect(squareWidget(tester, 'd8').piece, isNotNull);
      expect(squareWidget(tester, 'g4').piece, isNotNull);
    });
  }

  testWidgets('the menu tells how much would be lost', (tester) async {
    await startApp(tester);
    await play(tester, 'e2e4 e7e5 g1f3');
    await openMenu(tester);
    await tester.tap(find.text('New game'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You’re 2 moves in'), findsOneWidget);
  });

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('the menu can be used at ${size.width}x${size.height}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      // A scene that is still loading, as one can be chosen here.
      BoardView.loadScene = () => Completer<TableScene>().future;
      await startApp(tester, size: size, textScale: 3);
      await openMenu(tester);
      for (final choice in ['3D board', 'Flat board', 'Sounds', 'New game']) {
        await tester.ensureVisible(find.text(choice));
        await tester.pumpAndSettle();
        expect(find.text(choice).hitTestable(), findsOneWidget);
      }
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets('captured pieces lie beside the board', (tester) async {
    await startApp(tester);
    int icons() => find.byType(PieceIcon).evaluate().length;
    expect(icons(), 32);
    await play(tester, 'e2e4 d7d5 e4d5 d8d5');
    expect(icons(), 32);
    final last = tester.getRect(square('h8'));
    // Black's pawn lies on white's side and the other way round.
    final beside = [
      for (final e in find.byType(PieceIcon).evaluate())
        if (!tester
            .getRect(square('a8'))
            .expandToInclude(last)
            .expandToInclude(tester.getRect(square('a1')))
            .contains(tester.getCenter(find.byWidget(e.widget))))
          (
            (e.widget as PieceIcon).piece.isWhite,
            tester.getCenter(find.byWidget(e.widget)).dy,
          ),
    ];
    expect(beside, hasLength(2));
    for (final (isWhite, y) in beside) {
      expect(isWhite ? y < last.top : y > last.bottom, isTrue);
    }
  });

  testWidgets('the board turns to the player, unless told not to', (
    tester,
  ) async {
    await startApp(tester);
    double heightOf(String name) => tester.getCenter(square(name)).dy;
    expect(heightOf('a1'), greaterThan(heightOf('a8')));
    await play(tester, 'e2e4');
    expect(heightOf('a1'), lessThan(heightOf('a8')));

    await openMenu(tester);
    await tester.tap(find.text('Turn the board to each player'));
    await tester.pumpAndSettle();
    expect(heightOf('a1'), greaterThan(heightOf('a8')));

    // The choice is remembered.
    await restartApp(tester);
    expect(find.text('Black to move'), findsOneWidget);
    expect(heightOf('a1'), greaterThan(heightOf('a8')));
  });

  group('the main menu', () {
    testWidgets('starts a first game', (tester) async {
      await startApp(tester, stayInMenu: true);
      expect(find.text('Castlemates'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
      expect(find.text('New game'), findsNothing);
      // The board is there, but out of reach.
      expect(square('e2').hitTestable(), findsNothing);

      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      expect(find.text('Castlemates'), findsNothing);
      await play(tester, 'e2e4');
      expect(find.text('Black to move'), findsOneWidget);
    });

    testWidgets('continues the saved game or replaces it', (tester) async {
      await startApp(tester);
      await play(tester, 'e2e4 d7d5 e4d5');
      await restartApp(tester, stayInMenu: true);
      expect(find.text('Black to move, 2 moves in'), findsOneWidget);

      Future<void> askForNewGame() async {
        await tester.tap(find.text('New game'));
        await tester.pumpAndSettle();
        expect(find.textContaining('You’re 2 moves in'), findsOneWidget);
      }

      // Closing the question leaves everything as it was.
      await askForNewGame();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Continue'), findsOneWidget);

      await askForNewGame();
      await tester.tap(find.text('Keep playing'));
      await tester.pumpAndSettle();
      expect(find.text('Black to move'), findsOneWidget);
      expect(squareWidget(tester, 'd5').piece!.isWhite, isTrue);

      await restartApp(tester, stayInMenu: true);
      await askForNewGame();
      heard.clear();
      await tester.tap(find.text('Start new game'));
      await tester.pumpAndSettle();
      expect(find.text('White to move'), findsOneWidget);
      expect(squareWidget(tester, 'e2').piece, isNotNull);
      expect(heard, hasLength(1));
      await restartApp(tester, stayInMenu: true);
      expect(find.text('Play'), findsOneWidget);
    });

    testWidgets('shows the last game, or starts another', (tester) async {
      await startApp(tester);
      await play(tester, whiteWins);
      await restartApp(tester, stayInMenu: true);
      await tester.tap(find.text('Last game'));
      await tester.pumpAndSettle();
      expect(find.text('White wins'), findsOneWidget);

      await restartApp(tester, stayInMenu: true);
      await tester.tap(find.text('New game'));
      await tester.pumpAndSettle();
      expect(find.text('White to move'), findsOneWidget);
      expect(squareWidget(tester, 'd1').piece, isNotNull);
    });

    testWidgets('can be reached during a game', (tester) async {
      await startApp(tester);
      await play(tester, 'e2e4');
      await tester.tap(square('d7'));
      await tester.pump();
      await openMenu(tester);
      await tester.tap(find.text('Main menu'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Undo'), findsNothing);
      await enterGame(tester);
      expect(squareWidget(tester, 'e4').piece, isNotNull);
      expect(squareWidget(tester, 'd7').isSelected, isFalse);

      // Android's back button does the same, and only then closes the app.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Continue'), findsOneWidget);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      expect(await navigator.maybePop(), isFalse);
    });

    testWidgets('has the settings', (tester) async {
      await startApp(tester, stayInMenu: true);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Main menu'), findsNothing);
      expect(find.text('New game'), findsNothing);
      await tester.tap(find.text('Sounds'));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await enterGame(tester);
      await play(tester, 'e2e4');
      expect(heard, isEmpty);
    });

    testWidgets('a double tap does not reach the game', (tester) async {
      await startApp(tester);
      await play(tester, 'e2e4');
      final undoButton = tester.getCenter(find.byTooltip('Undo'));
      await restartApp(tester, stayInMenu: true);
      await tester.tap(find.text('Continue'));
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tapAt(undoButton);
      }
      await tester.pumpAndSettle();
      expect(squareWidget(tester, 'e4').piece, isNotNull);
    });

    testWidgets('nor does it without animations', (tester) async {
      await startApp(tester, size: const Size(844, 390));
      await play(tester, 'e2e4');
      final undoButton = tester.getCenter(find.byTooltip('Undo'));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      await restartApp(tester, stayInMenu: true);
      await tester.tap(find.text('Continue'));
      await tester.pump();
      // It is all there at once, but the second tap does nothing.
      expect(find.text('Black to move'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tapAt(undoButton);
      await tester.pumpAndSettle();
      expect(squareWidget(tester, 'e4').piece, isNotNull);
      await tester.tapAt(undoButton);
      await tester.pumpAndSettle();
      expect(squareWidget(tester, 'e4').piece, isNull);
    });

    testWidgets('does not change while it fades out', (tester) async {
      await startApp(tester);
      await play(tester, whiteWins);
      await restartApp(tester, stayInMenu: true);
      await tester.tap(find.text('New game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Last game'), findsOneWidget);
      expect(find.text('Play'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Last game'), findsNothing);
    });

    testWidgets('the screen reader does not find the hidden board', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await startApp(tester, stayInMenu: true);
      expect(find.semantics.byLabel('e2, white pawn'), findsNothing);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await enterGame(tester);
      expect(find.semantics.byLabel('e2, white pawn'), findsOne);
      semantics.dispose();
    });

    for (final (size, textScale) in [
      (const Size(320, 568), 3.0),
      (const Size(390, 844), 1.0),
      (const Size(568, 320), 3.0),
      (const Size(844, 390), 1.0),
      (const Size(1440, 900), 1.0),
    ]) {
      testWidgets('fits ${size.width}x${size.height}, text x$textScale', (
        tester,
      ) async {
        await startApp(tester);
        await play(tester, 'e2e4');
        await startApp(
          tester,
          size: size,
          textScale: textScale,
          stayInMenu: true,
        );
        for (final label in ['Continue', 'New game', 'Settings']) {
          await tester.ensureVisible(find.text(label));
          await tester.pumpAndSettle();
          expect(find.text(label).hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
