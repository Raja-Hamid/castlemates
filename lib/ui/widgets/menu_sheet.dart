import 'package:chess/constants/colors.dart';
import 'package:chess/storage/settings.dart';
import 'package:material_ui/material_ui.dart';

/// New game and the ways to see the board. Settings apply at once; the sheet
/// closes with true if a new game was asked for.
class MenuSheet extends StatefulWidget {
  final Settings settings;
  final ValueChanged<Settings> onChanged;

  /// Whether starting a new game would throw one away.
  final bool gameInProgress;

  const MenuSheet({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.gameInProgress,
  });

  @override
  State<MenuSheet> createState() => _MenuSheetState();
}

class _MenuSheetState extends State<MenuSheet> {
  late Settings _settings = widget.settings;
  bool _confirming = false;

  void _change({bool? turnBoard, bool? flatBoard}) {
    setState(
      () => _settings = Settings(
        turnBoard: turnBoard ?? _settings.turnBoard,
        flatBoard: flatBoard ?? _settings.flatBoard,
      ),
    );
    widget.onChanged(_settings);
  }

  void _newGame() {
    if (widget.gameInProgress && !_confirming) {
      setState(() => _confirming = true);
    } else {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _confirming
              ? [
                  Text("Start a new game?", style: text.titleLarge),
                  const SizedBox(height: 4),
                  Text("This game will be lost.", style: text.bodyMedium),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _newGame,
                    style: _filled,
                    child: const Text("Start new game"),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: _plain,
                    child: const Text("Keep playing"),
                  ),
                ]
              : [
                  _Choice(
                    title: "Turn the board to each player",
                    value: _settings.turnBoard,
                    onChanged: (value) => _change(turnBoard: value),
                  ),
                  _Choice(
                    title: "Flat board",
                    value: _settings.flatBoard,
                    onChanged: (value) => _change(flatBoard: value),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _newGame,
                    style: _filled,
                    child: const Text("New game"),
                  ),
                ],
        ),
      ),
    );
  }

  static final _filled = FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(56),
  );
  static final _plain = TextButton.styleFrom(
    minimumSize: const Size.fromHeight(56),
  );
}

class _Choice extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _Choice({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: Theme.of(context).textTheme.bodyLarge),
      value: value,
      onChanged: onChanged,
      activeThumbColor: CustomColors.cream,
      activeTrackColor: CustomColors.persimmon,
    );
  }
}
