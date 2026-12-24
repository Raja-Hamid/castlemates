# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

A local two-player (pass-and-play) chess app in Flutter. There is no AI opponent, networking or persistence.

## Commands

```sh
flutter pub get
flutter run                                   # add -d chrome / -d macos etc.
flutter analyze                               # flutter_lints defaults
flutter test
flutter test test/widget_test.dart            # single file
flutter test --plain-name "name of the test"  # single test
flutter build apk                             # or ios / web / macos
```

Recent Flutter SDKs (seen with 3.47) rewrite `pubspec.lock` on `pub get` and `analysis_options.yaml` when running these commands. Those edits come from the tool, not from your change.

## Current state

- `main.dart` launches `GameBoard` (`lib/ui/screens/game_board.dart`). `lib/ui/screens/chess_board.dart` is an unused, empty placeholder.
- `test/widget_test.dart` plays games by tapping the real app and checks that the whole board is reachable at several screen sizes. The rules have no unit tests of their own.
- `flutter_screenutil` is a declared dependency but is not used anywhere.

## Architecture

All game state and rules live in the private `_GameBoardState` in `game_board.dart`, managed with plain `setState`. There is no separate engine or model layer, so the rules can only be tested through the widget unless they are extracted first. The files in `lib/ui/widgets/` are presentational, except that the `ChessPiece` model and `ChessPieceType` enum are in `lib/ui/widgets/piece.dart`.

**Board coordinates.** `board[row][column]` is an 8×8 `List<List<ChessPiece?>>`. Row 0 is black's back rank and row 7 is white's, so white pawns move by -1. Moves are `[row, column]` lists.

**Turn flow.** `Square.onTap` → `pieceSelected` (select, reselect or move) → `movePiece` (captures, king position, check and checkmate, then flips `whiteTurn`). `pieceSelected` then recomputes `validMoves`, which drives the highlighting.

**Move generation has two layers:**
- `calculateRawValidMoves` gives per-piece movement and blocking, ignoring check.
- `calculateRealValidMoves(..., checkSimulation)` drops moves that leave the mover's own king in check, using `simulatedMoveIsSafe`. That method temporarily mutates `board` and the king position, calls `isKingInCheck`, then restores them.

`isKingInCheck` must pass `checkSimulation: false`; passing `true` would recurse infinitely.

**State that must stay in sync:**
- `whiteKingPosition` / `blackKingPosition` are cached separately from `board`. Any code that moves a king, including in simulation, must update them.
- `simulatedMoveIsSafe` only undoes a single from/to move. Moves that touch other squares (castling, en passant) need extra handling there and in `movePiece`.

**Naming traps:**
- `whiteCaptures` holds captured white pieces, not pieces captured by white. The same applies to `blackCaptures`.
- The top-level `isWhite(index)` in `lib/methods/methods.dart` is the colour of a square; `ChessPiece.isWhite` is the side.
- `isKingInCheck(bool king)` and `isCheckMate(isWhiteKing)` take `true` for the white king.

**Not implemented:** castling, en passant, promotion, stalemate and other draws.

**Layout.** `build` picks a tall layout (status bar on top, board between the capture trays) or a wide one (board plus side panel). The board size is computed from both dimensions; its `GridView` cannot scroll, so a board bigger than its space would be silently clipped.

**New game.** Any new state field must also be reset in `resetGame`, which lists every field by hand. It does no navigation; dialogs close themselves.

## Assets

Each piece type has one SVG in `assets/images/Chess Icons/` (the space in the path is intentional), shared by both sides and tinted with a `ColorFilter` in `Square` and `DeadPiece`.
