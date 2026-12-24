# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

A local two-player (pass-and-play) chess app in Flutter. There is no AI opponent, networking or persistence.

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
- `flutter_screenutil` is a declared dependency but is not used anywhere.

## Architecture

- `lib/game/` is pure Dart with no Flutter imports. `ChessGame` (`chess_game.dart`) owns the board, turn, captures and result, and is the only place that knows the rules.
- `lib/ui/` draws a `ChessGame` and holds only UI state (the selected square and its highlighted moves), using plain `setState`.

**Board coordinates.** A `BoardSquare` is a `({int row, int column})` record, so squares compare by value. Row 0 is black's back rank and row 7 is white's, so white pawns move by -1.

**Turn flow.** `Square.onTap` → `_GameBoardState.squareTapped` → `ChessGame.legalMovesFrom` to select, or `ChessGame.move` to play. `move` rejects illegal moves by returning false, then records the capture, flips the turn and updates `isCheck` and `status`.

**Move generation has two layers.** `_candidateMoves` gives per-piece movement, ignoring check. `legalMovesFrom` drops moves that leave the mover's own king attacked, using `_keepsKingSafe`, which plays the move on the real board and takes it back.

**Adding special moves.** `_movePiece` and the undo in `_keepsKingSafe` handle a single from/to move, so castling and en passant need extra handling in both. New state must also be added to `ChessGame.copy`, and `fromFen` currently ignores every field after the side to move.

**Naming traps:**
- `capturedPieces(white: true)` returns white pieces that were captured, not pieces captured by white.
- The top-level `isWhite(index)` in `lib/methods/methods.dart` is the colour of a square; `ChessPiece.isWhite` is the side.
- After checkmate, `isWhiteTurn` is the side that lost.

**Not implemented:** castling, en passant, promotion, stalemate and other draws.

**Layout.** `build` picks a tall layout (status bar on top, board between the capture trays) or a wide one (board plus side panel). The board size is computed from both dimensions; its `GridView` cannot scroll, so a board bigger than its space would be silently clipped.

## Assets

Each piece type has one SVG in `assets/images/Chess Icons/` (the space in the path is intentional), shared by both sides and mapped in `lib/ui/piece_images.dart` and tinted with a `ColorFilter` in `Square` and `DeadPiece`.
