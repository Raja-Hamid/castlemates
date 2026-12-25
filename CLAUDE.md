# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

A local two-player (pass-and-play) chess app in Flutter. There is no AI opponent or networking. The current game is saved on the device.

The app is called Castlemates to users and `tech.zephyro.chess` to the stores; the Dart package is still `chess`.

## Commands

```sh
flutter pub get
flutter run                                   # add -d chrome / -d macos etc.
flutter analyze                               # flutter_lints defaults
flutter test
flutter test test/chess_game_test.dart        # single file
flutter test --plain-name "name of the test"  # single test
flutter build apk                             # or ios / web / macos
```

Recent Flutter SDKs (seen with 3.47) rewrite `pubspec.lock` on `pub get` and `analysis_options.yaml` when running these commands. Those edits come from the tool, not from your change.

## Current state

- `main.dart` launches `GameBoard` (`lib/ui/screens/game_board.dart`). `lib/ui/screens/chess_board.dart` is an unused, empty placeholder.
- `test/chess_game_test.dart` tests the rules, including perft (move counts compared with published numbers). `test/widget_test.dart` plays games by tapping the real app and checks that the whole board is reachable at several screen sizes.
- `flutter_screenutil` and `cupertino_icons` are declared dependencies but are not used anywhere.
- Material widgets come from `package:material_ui/material_ui.dart`. `package:flutter/material.dart` is deprecated, so don't import it.
- Keep Gradle, the Android Gradle plugin and Kotlin (`android/settings.gradle`, `gradle-wrapper.properties`) within what Flutter supports, not simply the newest: see `maxKnownAndSupported*` in the SDK's `flutter_tools/lib/src/android/gradle_utils.dart`.

## Architecture

- `lib/game/` is pure Dart with no Flutter imports. `ChessGame` (`chess_game.dart`) owns the board, turn, captures and result, and is the only place that knows the rules.
- `lib/ui/` draws a `ChessGame` and holds only UI state (the selected square and its highlighted moves), using plain `setState`.

**Board coordinates.** A `BoardSquare` is a `({int row, int column})` record, so squares compare by value. Row 0 is black's back rank and row 7 is white's, so white pawns move by -1.

**Turn flow.** `Square.onTap` → `_GameBoardState.squareTapped` → `ChessGame.legalMovesFrom` to select, or `ChessGame.move` to play. Promotions first ask through `PromotionDialog`, since `move` requires `promoteTo` for them. `move` returns false, changing nothing, for anything illegal.

**Move generation has two layers.** `_candidateMoves` gives per-piece movement, ignoring check. `_legalMovesFrom` drops moves that leave the mover's own king attacked, using `_keepsKingSafe`, which plays the move on the real board and takes it back. The public `legalMovesFrom` also returns nothing once the game is over.

**Special moves.** Castling is a two-column king move; `_castlingRooks` holds the corners whose rook may still castle. En passant captures a square other than the destination, so always use `_captureSquare`. **Undo and saving replay the move list.** `beforeLastMove` returns a new game replayed from the start, and `SavedGame` (`lib/storage/`) stores only the moves, so nothing else needs saving. `SavedGame` is an instance, not static, because its queue of writes would otherwise leak between widget tests.

New state must also be added to `ChessGame.copy`, and to `_positionKey` if it changes which moves are available.

**Draws are automatic.** Threefold repetition and the 50-move rule end the game at once, where tournament rules would need a player to claim them.

**Naming traps:**
- `capturedPieces(white: true)` returns white pieces that were captured, not pieces captured by white.
- The top-level `isWhite(index)` in `lib/methods/methods.dart` is the colour of a square; `ChessPiece.isWhite` is the side.
- After checkmate, `isWhiteTurn` is the side that lost.

**Layout.** `build` picks a tall layout (status bar on top, board between the capture trays) or a wide one (board plus side panel). The board size is computed from both dimensions; its `GridView` cannot scroll, so a board bigger than its space would be silently clipped.

## Assets

Each piece type has one SVG in `assets/images/Chess Icons/` (the space in the path is intentional), shared by both sides. `lib/ui/piece_images.dart` maps types to files and relative sizes; `PieceIcon` tints and draws them everywhere.

Pieces have no outline, so anything one can stand on must be a mid-tone. A test checks that every such colour in `CustomColors` has 3:1 contrast with both white and black.

The app icon's source is `branding/icon.svg` (a rook formed by two facing profiles; the split background is part of the drawing). The PNGs, the Windows `.ico` and Android's vectors in `res/drawable/ic_launcher_*.xml` are exported from it by hand, so change them together.
