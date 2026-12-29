import 'package:chess/constants/colors.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/storage/settings.dart';
import 'package:chess/ui/widgets/arriving.dart';
import 'package:chess/ui/widgets/new_game_question.dart';
import 'package:chess/ui/widgets/piece_icon.dart';
import 'package:chess/ui/widgets/pressable.dart';
import 'package:material_ui/material_ui.dart';

/// How the players leave the game that is on the board.
enum MenuChoice { newGame, mainMenu }

/// The ways to see and hear the board, which apply at once, and during a game
/// the ways out of it, which close the sheet with a [MenuChoice].
class MenuSheet extends StatefulWidget {
  final bool isPlaying;
  final Settings settings;
  final ValueChanged<Settings> onChanged;

  /// How long the game is that a new one would throw away, e.g. "3 moves", or
  /// null if there is nothing to lose.
  final String? movesAtStake;

  /// Whether the players can choose between the 3D board and the flat one.
  final bool has3D;

  const MenuSheet({
    super.key,
    required this.isPlaying,
    required this.settings,
    required this.onChanged,
    required this.movesAtStake,
    required this.has3D,
  });

  @override
  State<MenuSheet> createState() => _MenuSheetState();
}

class _MenuSheetState extends State<MenuSheet> {
  late Settings _settings = widget.settings;
  bool _confirming = false;

  void _change({bool? turnBoard, bool? flatBoard, bool? sounds}) {
    setState(
      () => _settings = Settings(
        turnBoard: turnBoard ?? _settings.turnBoard,
        flatBoard: flatBoard ?? _settings.flatBoard,
        sounds: sounds ?? _settings.sounds,
      ),
    );
    widget.onChanged(_settings);
  }

  void _newGame() {
    if (widget.movesAtStake != null && !_confirming) {
      setState(() => _confirming = true);
    } else {
      Navigator.pop(context, MenuChoice.newGame);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_confirming) {
      return Arriving(
        duration: const Duration(milliseconds: 400),
        child: NewGameQuestion(
          movesAtStake: widget.movesAtStake!,
          onStart: _newGame,
          onKeep: () => Navigator.pop(context),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _buildMenu(Theme.of(context).textTheme),
    );
  }

  List<Widget> _buildMenu(TextTheme text) => [
    Row(
      children: [
        Expanded(
          child: Text(
            widget.isPlaying ? "Menu" : "Settings",
            style: text.titleLarge,
          ),
        ),
        IconButton(
          tooltip: "Close",
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded, size: 26),
        ),
      ],
    ),
    if (widget.has3D) ...[
      const SizedBox(height: 12),
      Row(
        children: [
          for (final flat in const [false, true]) ...[
            if (flat) const SizedBox(width: 12),
            Expanded(
              child: _BoardChoice(
                isFlat: flat,
                isChosen: _settings.flatBoard == flat,
                onTap: () => _change(flatBoard: flat),
              ),
            ),
          ],
        ],
      ),
    ],
    const SizedBox(height: 12),
    _Switch(
      title: "Turn the board to each player",
      value: _settings.turnBoard,
      onChanged: (value) => _change(turnBoard: value),
    ),
    _Switch(
      title: "Sounds",
      value: _settings.sounds,
      onChanged: (value) => _change(sounds: value),
    ),
    if (widget.isPlaying) ...[
      const SizedBox(height: 12),
      Pressable(
        child: FilledButton(
          onPressed: _newGame,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          child: const Text("New game"),
        ),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: () => Navigator.pop(context, MenuChoice.mainMenu),
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        child: const Text("Main menu"),
      ),
    ],
  ];
}

class _Switch extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _Switch({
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
      thumbColor: const WidgetStatePropertyAll(CustomColors.cream),
      // An icon, even an empty one, keeps the thumb the same size when off.
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? CustomColors.persimmon
            : CustomColors.aubergine.withValues(alpha: 0.45),
      ),
    );
  }
}

/// A picture of the board in 3D or flat, to choose it by.
class _BoardChoice extends StatelessWidget {
  final bool isFlat;
  final bool isChosen;
  final VoidCallback onTap;

  const _BoardChoice({
    required this.isFlat,
    required this.isChosen,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isChosen,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Pressable(
        child: Material(
          color: CustomColors.creamShade,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isChosen
                      ? CustomColors.persimmon
                      : CustomColors.persimmon.withValues(alpha: 0),
                  width: 3.5,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
              child: Column(
                children: [
                  SizedBox(
                    width: 104,
                    height: 72,
                    child: CustomPaint(
                      painter: _BoardPicture(isFlat: isFlat),
                      child: Align(
                        alignment: isFlat
                            ? const Alignment(0.16, 0.24)
                            : const Alignment(0.12, -0.5),
                        child: SizedBox.square(
                          dimension: isFlat ? 16 : 44,
                          child: const PieceIcon(
                            piece: ChessPiece(
                              type: ChessPieceType.rook,
                              isWhite: false,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isFlat ? "Flat board" : "3D board",
                    style: Theme.of(context).textTheme.labelLarge!
                        .copyWith(color: CustomColors.aubergine),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Four by four squares, from above or from a chair.
class _BoardPicture extends CustomPainter {
  final bool isFlat;

  const _BoardPicture({required this.isFlat});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // The far edge is shorter and the rows closer, unless seen from above.
    final far = isFlat ? h / 2 : w * 0.33, near = isFlat ? h / 2 : w * 0.5;
    final top = isFlat ? 0.0 : h * 0.36;
    final bottom = isFlat ? h : h * 0.9;
    Offset at(double column, double row) {
      final depth = isFlat ? row / 4 : row / 4 * (0.8 + 0.2 * row / 4);
      final half = far + (near - far) * depth;
      return Offset(
        w / 2 + (column / 2 - 1) * half,
        top + (bottom - top) * depth,
      );
    }

    Path quad(Offset a, Offset b, Offset c, Offset d) =>
        Path()..addPolygon([a, b, c, d], true);
    if (!isFlat) {
      final drop = Offset(0, h * 0.09);
      canvas.drawPath(
        quad(at(0, 4), at(4, 4), at(4, 4) + drop, at(0, 4) + drop),
        Paint()..color = CustomColors.aubergine,
      );
    }
    for (var row = 0; row < 4; row++) {
      for (var column = 0; column < 4; column++) {
        final c = column.toDouble(), r = row.toDouble();
        canvas.drawPath(
          quad(at(c, r), at(c + 1, r), at(c + 1, r + 1), at(c, r + 1)),
          Paint()
            ..color = CustomColors.tile(
              isLight: (row + column).isEven,
              isFlat: isFlat,
            ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BoardPicture old) => old.isFlat != isFlat;
}
