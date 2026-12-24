import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/methods/methods.dart';
import 'package:chess/ui/widgets/capture_tray.dart';
import 'package:chess/ui/widgets/square.dart';
import 'package:flutter/material.dart';

class GameBoard extends StatefulWidget {
  const GameBoard({super.key});

  @override
  State<GameBoard> createState() => _GameBoardState();
}

class _GameBoardState extends State<GameBoard> {
  ChessGame game = ChessGame();
  BoardSquare? selectedSquare;
  List<BoardSquare> validMoves = [];

  void squareTapped(BoardSquare square) {
    if (game.isOver) return;

    if (game.pieceAt(square)?.isWhite == game.isWhiteTurn) {
      setState(() {
        selectedSquare = square;
        validMoves = game.legalMovesFrom(square);
      });
    } else if (validMoves.contains(square)) {
      setState(() {
        game.move(selectedSquare!, square);
        _clearSelection();
      });
      if (game.isOver) _showCheckmateDialog();
    }
  }

  void _clearSelection() {
    selectedSquare = null;
    validMoves = [];
  }

  void resetGame() {
    setState(() {
      game = ChessGame();
      _clearSelection();
    });
  }

  // THE SIDE TO MOVE IS THE ONE THAT WAS MATED
  String get _winner => game.isWhiteTurn ? "Black" : "White";

  void _showCheckmateDialog() {
    // READ NOW: PLAY AGAIN RESETS THE GAME WHILE THE DIALOG IS STILL CLOSING
    final winner = _winner;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text("CHECKMATE!"),
        content: Text("$winner wins"),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              resetGame();
            },
            child: const Text("Play Again"),
          )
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
    if (game.isOver) return "Checkmate: $_winner wins";
    final turn = game.isWhiteTurn ? "White to move" : "Black to move";
    return game.isCheck ? "$turn (check)" : turn;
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
              _buildNewGameButton(),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, constraints) {
            final boardSize = max(
                0.0,
                min(constraints.maxWidth,
                    constraints.maxHeight - 2 * minTrayHeight));
            return Column(
              children: [
                Expanded(
                    child:
                        CaptureTray(pieces: game.capturedPieces(white: true))),
                _buildBoard(boardSize),
                Expanded(
                    child:
                        CaptureTray(pieces: game.capturedPieces(white: false))),
              ],
            );
          }),
        ),
      ],
    );
  }

  // LANDSCAPE, TABLET AND DESKTOP: BOARD WITH A SIDE PANEL
  Widget _buildWideLayout(BoxConstraints constraints) {
    const double minPanelWidth = 180;
    const double maxPanelWidth = 360;

    final boardSize = max(
        0.0, min(constraints.maxHeight, constraints.maxWidth - minPanelWidth));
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
                    child:
                        CaptureTray(pieces: game.capturedPieces(white: true))),
                _buildStatus(Alignment.center),
                const SizedBox(height: 8),
                _buildNewGameButton(),
                Expanded(
                    child:
                        CaptureTray(pieces: game.capturedPieces(white: false))),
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
      child: Text(
        _statusText,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildNewGameButton() {
    return OutlinedButton(
      onPressed: _newGamePressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Colors.white),
      ),
      child: const Text("New Game"),
    );
  }

  Widget _buildBoard(double size) {
    return SizedBox.square(
      dimension: size,
      child: GridView.builder(
          itemCount: 8 * 8,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 8),
          itemBuilder: (context, index) {
            final square = (row: index ~/ 8, column: index % 8);

            return Square(
              isWhite: isWhite(index),
              piece: game.pieceAt(square),
              isSelected: square == selectedSquare,
              isValidMove: validMoves.contains(square),
              onTap: () => squareTapped(square),
            );
          }),
    );
  }
}
