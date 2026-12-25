import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/storage/saved_game.dart';
import 'package:chess/storage/settings.dart';
import 'package:chess/ui/widgets/board_view.dart';
import 'package:chess/ui/widgets/menu_sheet.dart';
import 'package:chess/ui/widgets/promotion_sheet.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class GameBoard extends StatefulWidget {
  /// The game to continue, or null for a new one.
  final ChessGame? initialGame;
  final Settings initialSettings;

  const GameBoard({
    super.key,
    this.initialGame,
    this.initialSettings = const Settings(),
  });

  @override
  State<GameBoard> createState() => _GameBoardState();
}

class _GameBoardState extends State<GameBoard> {
  final _savedGame = SavedGame();
  late ChessGame game = widget.initialGame ?? ChessGame();
  late Settings settings = widget.initialSettings;
  BoardSquare? selectedSquare;
  List<BoardSquare> validMoves = [];

  Future<void> squareTapped(BoardSquare square) async {
    if (game.isOver) return;

    if (square == selectedSquare) {
      setState(_clearSelection);
      return;
    }

    if (game.pieceAt(square)?.isWhite == game.isWhiteTurn) {
      HapticFeedback.selectionClick();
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
      promoteTo = await _showSheet<ChessPieceType>(
        PromotionSheet(isWhite: game.isWhiteTurn),
      );
      // Closed without choosing: the move is not played.
      if (promoteTo == null || !mounted) return;
    }

    setState(() {
      game.move(from, square, promoteTo: promoteTo);
      _clearSelection();
    });
    _savedGame.save(game);
  }

  void _clearSelection() {
    selectedSquare = null;
    validMoves = [];
  }

  void _replaceGame(ChessGame newGame) {
    setState(() {
      game = newGame;
      _clearSelection();
    });
    _savedGame.save(game);
  }

  void _undoPressed() => _replaceGame(game.beforeLastMove());

  Future<void> _menuPressed() async {
    final newGame = await _showSheet<bool>(
      MenuSheet(
        settings: settings,
        gameInProgress: game.hasStarted && !game.isOver,
        onChanged: (changed) {
          setState(() => settings = changed);
          changed.save();
        },
      ),
    );
    if (newGame == true && mounted) _replaceGame(ChessGame());
  }

  Future<T?> _showSheet<T>(Widget sheet) => showModalBottomSheet<T>(
    context: context,
    backgroundColor: CustomColors.cream,
    // The board stays visible: a choice is about what is on it.
    barrierColor: CustomColors.aubergine.withValues(alpha: 0.35),
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) =>
        MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5, child: sheet),
  );

  /// Who plays, or how the game ended, and why.
  (String, String?) get _status {
    final side = game.isWhiteTurn ? "White" : "Black";
    final other = game.isWhiteTurn ? "Black" : "White";
    return switch (game.status) {
      GameStatus.playing => (
        "$side to move",
        game.isCheck ? "The king is in check" : null,
      ),
      GameStatus.checkmate => ("$other wins", "Checkmate"),
      GameStatus.stalemate => ("It's a draw", "$side has no legal move"),
      GameStatus.insufficientMaterial => (
        "It's a draw",
        "Too few pieces left to checkmate",
      ),
      GameStatus.threefoldRepetition => (
        "It's a draw",
        "The same position came up three times",
      ),
      GameStatus.fiftyMoveRule => (
        "It's a draw",
        "50 moves without a capture or pawn move",
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: CustomColors.room(isWhites: game.isWhitesMoment),
        // Larger text would leave no room for the board on small screens.
        body: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final isWide = size.width > size.height;
              // Room for the headline above the board and the buttons below.
              final top = min(116.0, size.height * 0.16);
              const bottom = 80.0;
              final side = min(340.0, size.width * 0.36);

              return Stack(
                fit: StackFit.expand,
                children: [
                  BoardView(
                    game: game,
                    selected: selectedSquare,
                    moves: validMoves,
                    fromWhite: !settings.turnBoard || game.isWhiteTurn,
                    isFlat: settings.flatBoard,
                    insets: isWide
                        ? EdgeInsets.fromLTRB(
                            safe.left + 12,
                            safe.top + 8,
                            safe.right + side,
                            safe.bottom + 8,
                          )
                        : EdgeInsets.fromLTRB(
                            safe.left + 10,
                            safe.top + top,
                            safe.right + 10,
                            safe.bottom + bottom,
                          ),
                    onSquareTapped: squareTapped,
                  ),
                  if (isWide)
                    Positioned(
                      top: safe.top,
                      right: safe.right,
                      bottom: safe.bottom,
                      width: side,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(child: _buildStatus()),
                            const SizedBox(height: 16),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _buildButtons(),
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    Positioned(
                      left: safe.left + 20,
                      top: safe.top + 8,
                      right: safe.right + 20,
                      height: top - 8,
                      child: _buildStatus(),
                    ),
                    Positioned(
                      right: safe.right + 16,
                      bottom: safe.bottom + 14,
                      child: _buildButtons(),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatus() {
    final (headline, detail) = _status;
    final text = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      // Screen readers announce every change.
      liveRegion: true,
      child: FittedBox(
        // As large as the room allows: whose turn it is matters most.
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              headline,
              style: text.headlineLarge!.copyWith(color: CustomColors.cream),
            ),
            if (detail != null)
              Text(
                detail,
                style: text.bodyLarge!.copyWith(color: CustomColors.cream),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildButtons() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (game.isOver) ...[
          FilledButton(
            onPressed: () => _replaceGame(ChessGame()),
            style: FilledButton.styleFrom(
              backgroundColor: CustomColors.cream,
              foregroundColor: CustomColors.aubergine,
              minimumSize: const Size(0, 52),
              padding: const EdgeInsets.symmetric(horizontal: 24),
            ),
            child: const Text("Play again"),
          ),
          const SizedBox(width: 10),
        ],
        _RoundButton(
          tooltip: "Undo",
          icon: Icons.undo_rounded,
          onPressed: game.hasStarted ? _undoPressed : null,
        ),
        const SizedBox(width: 10),
        _RoundButton(
          tooltip: "Menu",
          icon: Icons.menu_rounded,
          onPressed: _menuPressed,
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(52),
        foregroundColor: CustomColors.aubergine,
        backgroundColor: CustomColors.cream,
        disabledForegroundColor: CustomColors.cream.withValues(alpha: 0.6),
        disabledBackgroundColor: CustomColors.cream.withValues(alpha: 0.16),
      ),
      icon: Icon(icon, size: 26),
    );
  }
}
