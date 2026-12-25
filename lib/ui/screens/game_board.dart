import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/methods/methods.dart';
import 'package:chess/storage/saved_game.dart';
import 'package:chess/ui/widgets/capture_tray.dart';
import 'package:chess/ui/widgets/promotion_dialog.dart';
import 'package:chess/ui/widgets/square.dart';
import 'package:material_ui/material_ui.dart';

class GameBoard extends StatefulWidget {
  /// The game to continue, or null for a new one.
  final ChessGame? initialGame;

  const GameBoard({super.key, this.initialGame});

  @override
  State<GameBoard> createState() => _GameBoardState();
}

class _GameBoardState extends State<GameBoard> {
  final _savedGame = SavedGame();
  late ChessGame game = widget.initialGame ?? ChessGame();
  BoardSquare? selectedSquare;
  List<BoardSquare> validMoves = [];

  Future<void> squareTapped(BoardSquare square) async {
    if (game.isOver) return;

    if (game.pieceAt(square)?.isWhite == game.isWhiteTurn) {
      setState(() {
        selectedSquare = square;
        validMoves = game.legalMovesFrom(square);
      });
      return;
    }

    if (!validMoves.contains(square)) return;
    final from = selectedSquare!;

    ChessPieceType? promoteTo;
    if (game.isPromotion(from, square)) {
      promoteTo = await showDialog<ChessPieceType>(
        context: context,
        builder: (_) => PromotionDialog(isWhite: game.isWhiteTurn),
      );
      // CLOSED WITHOUT CHOOSING: THE MOVE IS NOT PLAYED
      if (promoteTo == null || !mounted) return;
    }

    setState(() {
      game.move(from, square, promoteTo: promoteTo);
      _clearSelection();
    });
    _savedGame.save(game);
    if (game.isOver) _showGameOverDialog();
  }

  void _clearSelection() {
    selectedSquare = null;
    validMoves = [];
  }

  void resetGame() => _replaceGame(ChessGame());

  void _undoPressed() => _replaceGame(game.beforeLastMove());

  void _replaceGame(ChessGame newGame) {
    setState(() {
      game = newGame;
      _clearSelection();
    });
    _savedGame.save(game);
  }

  // THE SIDE TO MOVE IS THE ONE THAT WAS MATED
  String get _winner => game.isWhiteTurn ? "Black" : "White";

  void _showGameOverDialog() {
    // READ NOW: PLAY AGAIN RESETS THE GAME WHILE THE DIALOG IS STILL CLOSING
    final title = game.status == GameStatus.checkmate
        ? "CHECKMATE!"
        : "It's a draw";
    final message = switch (game.status) {
      GameStatus.checkmate => "$_winner wins",
      GameStatus.stalemate =>
        "Stalemate: ${game.isWhiteTurn ? "White" : "Black"} has no legal move",
      GameStatus.insufficientMaterial =>
        "Neither side has enough pieces left to checkmate",
      GameStatus.threefoldRepetition =>
        "The same position has occurred three times",
      GameStatus.fiftyMoveRule =>
        "50 moves each without a capture or pawn move",
      GameStatus.playing => "",
    };

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              resetGame();
            },
            child: const Text("Play Again"),
          ),
        ],
      ),
    );
  }

  // NEW GAME BUTTON: ASK FIRST IF A GAME IS IN PROGRESS
  Future<void> _newGamePressed() async {
    if (game.hasStarted && !game.isOver) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: const Text("Start a new game?"),
          content: const Text("The current game will be lost."),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text("Start New Game"),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    resetGame();
  }

  String get _statusText {
    final turn = game.isWhiteTurn ? "White to move" : "Black to move";
    return switch (game.status) {
      GameStatus.playing => game.isCheck ? "$turn (check)" : turn,
      GameStatus.checkmate => "Checkmate: $_winner wins",
      GameStatus.stalemate => "Draw: stalemate",
      GameStatus.insufficientMaterial => "Draw: insufficient material",
      GameStatus.threefoldRepetition => "Draw: threefold repetition",
      GameStatus.fiftyMoveRule => "Draw: 50-move rule",
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CustomColors.backgroundColor,
      body: SafeArea(
        // LARGER TEXT WOULD PUSH THE BOARD OFF SMALL SCREENS
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 2,
          child: LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth > constraints.maxHeight
                ? _buildWideLayout(constraints)
                : _buildTallLayout(),
          ),
        ),
      ),
    );
  }

  // PORTRAIT: STATUS ON TOP, BOARD BETWEEN THE CAPTURE TRAYS
  Widget _buildTallLayout() {
    const double minTrayHeight = 40;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(child: _buildStatus(Alignment.centerLeft)),
              const SizedBox(width: 8),
              _buildButtons(),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final boardSize = max(
                0.0,
                min(
                  constraints.maxWidth,
                  constraints.maxHeight - 2 * minTrayHeight,
                ),
              );
              return Column(
                children: [
                  Expanded(
                    child: CaptureTray(
                      pieces: game.capturedPieces(white: true),
                    ),
                  ),
                  _buildBoard(boardSize),
                  Expanded(
                    child: CaptureTray(
                      pieces: game.capturedPieces(white: false),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  // LANDSCAPE, TABLET AND DESKTOP: BOARD WITH A SIDE PANEL
  Widget _buildWideLayout(BoxConstraints constraints) {
    const double minPanelWidth = 180;
    const double maxPanelWidth = 360;

    final boardSize = max(
      0.0,
      min(constraints.maxHeight, constraints.maxWidth - minPanelWidth),
    );
    final panelWidth = min(maxPanelWidth, constraints.maxWidth - boardSize);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildBoard(boardSize),
        SizedBox(
          width: panelWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                Expanded(
                  child: CaptureTray(pieces: game.capturedPieces(white: true)),
                ),
                _buildStatus(Alignment.center),
                const SizedBox(height: 8),
                _buildButtons(),
                Expanded(
                  child: CaptureTray(pieces: game.capturedPieces(white: false)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ONE LINE, SHRUNK TO FIT, SO THE BOARD NEVER MOVES WHEN THE TEXT CHANGES
  Widget _buildStatus(Alignment alignment) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Semantics(
        // SCREEN READERS ANNOUNCE EVERY CHANGE
        liveRegion: true,
        child: Text(
          _statusText,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // LARGER TEXT HERE WOULD LEAVE NO ROOM FOR THE STATUS ON SMALL SCREENS
  Widget _buildButtons() {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      // ONE BELOW THE OTHER IF THE SIDE PANEL IS TOO NARROW
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          IconButton(
            onPressed: game.hasStarted ? _undoPressed : null,
            tooltip: "Undo",
            color: Colors.white,
            disabledColor: Colors.white38,
            icon: const Icon(Icons.undo),
          ),
          OutlinedButton(
            onPressed: _newGamePressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white),
            ),
            child: const Text("New Game"),
          ),
        ],
      ),
    );
  }

  Widget _buildBoard(double size) {
    final lastMove = game.lastMove;

    return SizedBox.square(
      dimension: size,
      child: GridView.builder(
        itemCount: 8 * 8,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 8,
        ),
        itemBuilder: (context, index) {
          final square = (row: index ~/ 8, column: index % 8);

          final piece = game.pieceAt(square);

          return Square(
            name: square.name,
            isWhite: isWhite(index),
            piece: piece,
            isSelected: square == selectedSquare,
            isValidMove: validMoves.contains(square),
            isLastMove: square == lastMove?.from || square == lastMove?.to,
            isCheckedKing:
                game.isCheck &&
                piece?.type == ChessPieceType.king &&
                piece?.isWhite == game.isWhiteTurn,
            onTap: () => squareTapped(square),
          );
        },
      ),
    );
  }
}
