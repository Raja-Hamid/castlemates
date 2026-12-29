import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/ui/status.dart';
import 'package:chess/ui/widgets/pressable.dart';
import 'package:material_ui/material_ui.dart';

/// What the app opens with: its name over the sky, and the ways into a game.
class MainMenu extends StatelessWidget {
  /// The game on the board.
  final ChessGame game;

  /// Everything beside the board, rather than above and below it.
  final bool isWide;
  final VoidCallback onEnter, onNewGame, onSettings;

  const MainMenu({
    super.key,
    required this.game,
    required this.isWide,
    required this.onEnter,
    required this.onNewGame,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Semantics(
            header: true,
            child: Text(
              "Castlemates",
              style: text.headlineLarge!.copyWith(
                color: CustomColors.cream,
                fontSize: 66,
                letterSpacing: -2,
              ),
            ),
          ),
        ),
        Text(
          "Chess for two, face to face",
          style: text.bodyLarge!.copyWith(color: CustomColors.cream),
        ),
      ],
    );
    final buttons = _buildButtons(text);

    if (isWide) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [title, const SizedBox(height: 24), buttons],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        title,
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: buttons,
          ),
        ),
      ],
    );
  }

  Widget _buildButtons(TextTheme text) {
    final isUnderWay = game.hasStarted && !game.isOver;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isUnderWay)
          _PrimaryButton(
            label: "Continue",
            detail: gameSoFar(game),
            onPressed: onEnter,
          )
        else
          _PrimaryButton(
            label: game.isOver ? "New game" : "Play",
            onPressed: game.isOver ? onNewGame : onEnter,
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (game.hasStarted) ...[
              Expanded(
                child: _SecondaryButton(
                  label: isUnderWay ? "New game" : "Last game",
                  onPressed: isUnderWay ? onNewGame : onEnter,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: _SecondaryButton(label: "Settings", onPressed: onSettings),
            ),
          ],
        ),
      ],
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final String? detail;
  final VoidCallback onPressed;

  const _PrimaryButton({
    required this.label,
    this.detail,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: CustomColors.cream,
          foregroundColor: CustomColors.aubergine,
          minimumSize: const Size.fromHeight(68),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: text.titleLarge!.copyWith(fontSize: 23)),
            if (detail case final detail?)
              Text(
                detail,
                textAlign: TextAlign.center,
                style: text.bodyMedium!.copyWith(fontSize: 16),
              ),
          ],
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _SecondaryButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: CustomColors.darkGlaze,
          foregroundColor: CustomColors.cream,
          minimumSize: const Size.fromHeight(56),
          // At night the hills are as dark as the button.
          side: BorderSide(color: CustomColors.cream.withValues(alpha: 0.35)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      ),
    );
  }
}
