import 'package:chess/ui/widgets/pressable.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before a new game throws away the one that is being played.
class NewGameQuestion extends StatelessWidget {
  /// How long that game is, e.g. "3 moves".
  final String movesAtStake;
  final VoidCallback onStart, onKeep;

  const NewGameQuestion({
    super.key,
    required this.movesAtStake,
    required this.onStart,
    required this.onKeep,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text("Start a new game?", style: text.titleLarge),
        const SizedBox(height: 6),
        Text(
          "You’re $movesAtStake in, and this game can’t be brought back.",
          style: text.bodyMedium,
        ),
        const SizedBox(height: 20),
        Pressable(
          child: FilledButton(
            onPressed: onStart,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            child: const Text("Start new game"),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onKeep,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          child: const Text("Keep playing"),
        ),
      ],
    );
  }
}
