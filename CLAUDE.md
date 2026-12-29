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

- `main.dart` launches `GameBoard` (`lib/ui/screens/game_board.dart`), the only screen. It opens with the main menu, which is a state of this screen (`_isInMenu`) and not a route, so the camera can move from one to the other.
- `test/chess_game_test.dart` tests the rules, including perft (move counts compared with published numbers). `test/widget_test.dart` plays games by tapping the real app and checks that the whole board is reachable at several screen sizes. It plays on the flat board, because `flutter test` cannot draw the 3D scene; `test/table_camera_test.dart` covers the camera and taps in 3D. How the scene looks can only be checked by running the app.
- `flutter_screenutil` and `cupertino_icons` are declared dependencies but are not used anywhere.
- Material widgets come from `package:material_ui/material_ui.dart`. `package:flutter/material.dart` is deprecated, so don't import it.
- Keep Gradle, the Android Gradle plugin and Kotlin (`android/settings.gradle`, `gradle-wrapper.properties`) within what Flutter supports, not simply the newest: see `maxKnownAndSupported*` in the SDK's `flutter_tools/lib/src/android/gradle_utils.dart`.

## Architecture

- `lib/game/` is pure Dart with no Flutter imports. `ChessGame` (`chess_game.dart`) owns the board, turn, captures and result, and is the only place that knows the rules.
- `lib/scene/` is the 3D table, drawn with `flutter_scene`. `TableScene` owns the pieces, light and colours, `Landscape` the country around the board, and `TableCamera` is pure maths: it frames the board between the controls and maps taps to the board.
- `lib/ui/` holds only UI state (the selected square and its highlighted moves), using plain `setState`. `BoardView` joins the two.

**Board coordinates.** A `BoardSquare` is a `({int row, int column})` record, so squares compare by value. Row 0 is black's back rank and row 7 is white's, so white pawns move by -1.

**Turn flow.** A tap → `TableScene.squareAt` (or `Square.onTap` for screen readers and the flat board) → `_GameBoardState.squareTapped` → `ChessGame.legalMovesFrom` to select, or `ChessGame.move` to play. Promotions first ask through `PromotionSheet`, since `move` requires `promoteTo` for them. `move` returns false, changing nothing, for anything illegal.

**Move generation has two layers.** `_candidateMoves` gives per-piece movement, ignoring check. `_legalMovesFrom` drops moves that leave the mover's own king attacked, using `_keepsKingSafe`, which plays the move on the real board and takes it back. The public `legalMovesFrom` also returns nothing once the game is over.

**Special moves.** Castling is a two-column king move; `_castlingRooks` holds the corners whose rook may still castle. En passant captures a square other than the destination, so always use `_captureSquare`.

**Undo and saving replay the move list.** `beforeLastMove` returns a new game replayed from the start, and `SavedGame` (`lib/storage/`) stores only the moves, so nothing else needs saving. `SavedGame` is an instance, not static, because its queue of writes would otherwise leak between widget tests.

New state must also be added to `ChessGame.copy`, and to `_positionKey` if it changes which moves are available.

**Draws are automatic.** Threefold repetition and the 50-move rule end the game at once, where tournament rules would need a player to claim them.

**Naming traps:**
- `capturedPieces(white: true)` returns white pieces that were captured, not pieces captured by white.
- After checkmate, `isWhiteTurn` is the side that lost.

**3D scene.** `TableScene.show` is given a position, compares it with where the pieces stand and moves each to its place, so moves, captures, castling, undo and new games have no animation code of their own. World units are squares, y is up, and white sits at +z.

- The view renders on demand to save battery: anything new that animates must keep `TableScene.isMoving` true until it is done, or it freezes halfway.
- `flutter_scene` is pinned to an exact version, since it changes a lot before 1.0. Its guides for writing scenes are in the package's `skills/` folder.
- It needs Flutter GPU, which is switched on per platform (`Info.plist`, `AndroidManifest.xml`, `main.cpp`, `my_application.cc`). Where that is missing, or if the players choose it in the menu, `BoardView` draws the board flat.
- The first build for a platform compiles the engine's shaders and takes minutes without printing anything.

**Main menu and country.** `BoardView._risen` runs from the main menu (0) to a player's chair (1) and drives the camera's pitch, turn and insets. It is day while White plays and night for Black. The menu always looks from White's side, so `groundAt` stays low there, and the castle and trees on that side only come out of the ground as the camera rises. `PaintedLandscape` is the same country in 2D, for the flat board and while the scene loads.

**Sound.** In 3D, `TableScene.update` reports each sound through `onSound` as a piece lands or the king has fallen. Changes that are drawn at once (flat board, reduced motion) get one sound from `BoardView`. `TableSounds` (`lib/sound/`) plays them; widget tests replace it through `BoardView.createSounds`.

**Flat board.** `FlatBoard` works the same way: it matches the pieces with each position and slides them there, and one controller runs the slide, the fall of a beaten king and the turn of the board. `Square` draws only the tile.

**Texts.** All status wording is in `lib/ui/status.dart`, without Flutter, so it is tested on its own. Open sheets through `_GameBoardState._showSheet`, which keeps taps from falling through while one closes.

**Layout.** The scene fills the screen, and `GameBoard` passes `BoardView` the insets its controls take: headline above and buttons below, or both at the side when the window is wide.

## Assets

`assets/models/pieces.bin` is made by `tool/sculpt_pieces.py` (its header says how to run it and what the file holds). The rook's outline is read from `branding/icon.svg`.

`assets/sounds/` is made by `tool/make_sounds.py`; change the script, not the files.

The SVGs in `assets/images/Chess Icons/` (the space in the path is intentional) are used for promotion choices and the flat board. `lib/ui/piece_images.dart` maps types to files and relative sizes; `PieceIcon` tints and draws them.

All colours are in `CustomColors`. The country is persimmon on white's turn and aubergine on black's; a test checks that both pieces and the headline stand out.

The typeface is Gabarito, whose licence is next to it in `assets/fonts/`.

The app icon's source is `branding/icon.svg` (a rook formed by two facing profiles; the split background is part of the drawing). The PNGs, the Windows `.ico` and Android's vectors in `res/drawable/ic_launcher_*.xml` are exported from it by hand, so change them together.
