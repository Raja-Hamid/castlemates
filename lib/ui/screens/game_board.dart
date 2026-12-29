import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/storage/saved_game.dart';
import 'package:chess/storage/settings.dart';
import 'package:chess/ui/status.dart';
import 'package:chess/ui/widgets/arriving.dart';
import 'package:chess/ui/widgets/board_view.dart';
import 'package:chess/ui/widgets/fading.dart';
import 'package:chess/ui/widgets/main_menu.dart';
import 'package:chess/ui/widgets/menu_sheet.dart';
import 'package:chess/ui/widgets/new_game_question.dart';
import 'package:chess/ui/widgets/pressable.dart';
import 'package:chess/ui/widgets/promotion_sheet.dart';
import 'package:chess/ui/widgets/sheet_card.dart';
import 'package:chess/ui/widgets/status_text.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The only screen: the board, with the main menu or a game around it.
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
  bool _isInMenu = true;
  bool _hasSheet = false;
  bool _has3D = true;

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

    if (!validMoves.contains(square)) {
      setState(_clearSelection);
      return;
    }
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
    final choice = await _showSheet<MenuChoice>(
      MenuSheet(
        isPlaying: !_isInMenu,
        settings: settings,
        has3D: _has3D,
        movesAtStake: _movesAtStake,
        onChanged: (changed) {
          setState(() => settings = changed);
          changed.save();
        },
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case MenuChoice.newGame:
        _replaceGame(ChessGame());
      case MenuChoice.mainMenu:
        _leaveGame();
      case null:
    }
  }

  /// How much a new game would throw away, or null if there is nothing to lose.
  String? get _movesAtStake =>
      game.hasStarted && !game.isOver ? movesIn(game) : null;

  void _enterGame() => setState(() => _isInMenu = false);

  void _leaveGame() => setState(() {
    _isInMenu = true;
    _clearSelection();
  });

  /// From the main menu.
  Future<void> _newGamePressed() async {
    if (_movesAtStake case final moves?) {
      final isSure = await _showSheet<bool>(
        Builder(
          builder: (context) => NewGameQuestion(
            movesAtStake: moves,
            onStart: () => Navigator.pop(context, true),
            onKeep: () => Navigator.pop(context, false),
          ),
        ),
      );
      if (isSure == null || !mounted) return;
      if (!isSure) return _enterGame();
    }
    _replaceGame(ChessGame());
    _enterGame();
  }

  /// While a sheet closes, taps would already fall through to the game: the
  /// second one of a double tap could undo what the first one chose.
  Future<T?> _showSheet<T>(Widget sheet) {
    setState(() => _hasSheet = true);
    return showSheetCard<T>(
      context,
      sheet,
      onClosed: () {
        if (mounted) setState(() => _hasSheet = false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);

    // Android's back button leads out of the game before it closes the app.
    return PopScope(
      canPop: _isInMenu,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveGame();
      },
      child: _buildScreen(safe),
    );
  }

  Widget _buildScreen(EdgeInsets safe) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: CustomColors.room(isWhites: game.isWhitesMoment),
        // Larger text would leave no room for the board on small screens.
        body: AbsorbPointer(
          absorbing: _hasSheet,
          child: MediaQuery.withClampedTextScaling(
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
                      hasSounds: settings.sounds,
                      isInMenu: _isInMenu,
                      // The sky is above the board, with the name in it.
                      menuInsets: isWide
                          ? EdgeInsets.fromLTRB(
                              safe.left + 24,
                              size.height * 0.4,
                              safe.right + side + 24,
                              safe.bottom + 8,
                            )
                          : EdgeInsets.fromLTRB(
                              safe.left + 22,
                              size.height * 0.44,
                              safe.right + 22,
                              safe.bottom + size.height * 0.2,
                            ),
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
                      on3DUnavailable: () => setState(() => _has3D = false),
                    ),
                    _Shade(
                      isDay: game.isWhitesMoment,
                      isWide: isWide,
                      // In a game the board begins where the text ends.
                      solid: isWide
                          ? safe.right + side - (_isInMenu ? 0 : 14)
                          : safe.top + top - 22,
                      fade: !isWide
                          ? 50
                          : _isInMenu
                          ? 80
                          : 36,
                    ),
                    Fading(
                      isShown: !_isInMenu,
                      child: _buildControls(
                        safe,
                        isWide: isWide,
                        top: top,
                        side: side,
                      ),
                    ),
                    Fading(
                      isShown: _isInMenu,
                      child: Padding(
                        padding: isWide
                            ? EdgeInsets.fromLTRB(
                                size.width - safe.right - side,
                                safe.top + 8,
                                safe.right + 20,
                                safe.bottom + 8,
                              )
                            : EdgeInsets.fromLTRB(
                                safe.left + 20,
                                safe.top + 20,
                                safe.right + 20,
                                safe.bottom + 16,
                              ),
                        child: MainMenu(
                          game: game,
                          isWide: isWide,
                          onEnter: _enterGame,
                          onNewGame: _newGamePressed,
                          onSettings: _menuPressed,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildControls(
    EdgeInsets safe, {
    required bool isWide,
    required double top,
    required double side,
  }) {
    return Stack(
      children: [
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
                    child: _buildButtons(fill: false),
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
            left: safe.left + 16,
            right: safe.right + 16,
            bottom: safe.bottom + 12,
            child: _buildButtons(fill: true),
          ),
        ],
      ],
    );
  }

  Widget _buildStatus() {
    final selected = selectedSquare;
    final status = statusOf(
      game,
      blocked: selected != null && validMoves.isEmpty
          ? game.pieceAt(selected)?.type
          : null,
    );
    return StatusText(headline: status.headline, detail: status.detail);
  }

  /// [fill] stretches the button that matters most over the space that is left.
  Widget _buildButtons({required bool fill}) {
    // It comes once the pieces are at rest.
    final playAgain = Arriving(
      duration: const Duration(milliseconds: 1100),
      delay: 0.6,
      child: Pressable(
        child: FilledButton(
          onPressed: () => _replaceGame(ChessGame()),
          style: FilledButton.styleFrom(
            backgroundColor: CustomColors.cream,
            foregroundColor: CustomColors.aubergine,
            minimumSize: const Size(0, 56),
            padding: const EdgeInsets.symmetric(horizontal: 24),
          ),
          child: const Text("Play again"),
        ),
      ),
    );
    final buttons = [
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
    ];
    // Undo and the menu stay where they are when the game ends.
    return Row(
      mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (fill && game.isOver) ...[
          Expanded(child: playAgain),
          const SizedBox(width: 10),
        ],
        ...buttons,
        if (!fill && game.isOver) ...[const SizedBox(width: 10), playAgain],
      ],
    );
  }
}

/// Evens out the country behind the largest texts, so that they can be read.
class _Shade extends StatelessWidget {
  final bool isDay, isWide;

  /// How far it reaches from the edge, and over how much more it fades out.
  final double solid, fade;

  const _Shade({
    required this.isDay,
    required this.isWide,
    required this.solid,
    required this.fade,
  });

  @override
  Widget build(BuildContext context) {
    final color = CustomColors.sky(isDay: isDay);
    final extent = solid + fade;
    return Positioned(
      top: 0,
      right: 0,
      left: isWide ? null : 0,
      bottom: isWide ? 0 : null,
      width: isWide ? extent : null,
      height: isWide ? null : extent,
      child: IgnorePointer(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 1100),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: isWide ? Alignment.centerRight : Alignment.topCenter,
              end: isWide ? Alignment.centerLeft : Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.94),
                color.withValues(alpha: 0.84),
                color.withValues(alpha: 0),
              ],
              stops: [0, solid / extent, 1],
            ),
          ),
        ),
      ),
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
    return Pressable(
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(56),
          foregroundColor: CustomColors.aubergine,
          backgroundColor: CustomColors.cream,
          disabledForegroundColor: CustomColors.cream.withValues(alpha: 0.6),
          disabledBackgroundColor: CustomColors.cream.withValues(alpha: 0.16),
        ),
        icon: Icon(icon, size: 26),
      ),
    );
  }
}
