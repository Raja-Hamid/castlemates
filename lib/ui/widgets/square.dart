import 'package:chess/constants/colors.dart';
import 'package:chess/game/piece.dart';
import 'package:material_ui/material_ui.dart';

/// One square, as screen readers and taps see it. It draws itself, but not the
/// piece on it, when [isFlat]; otherwise the 3D scene shows through.
class Square extends StatelessWidget {
  /// The algebraic name, e.g. "e4", read out by screen readers.
  final String name;
  final bool isLight;
  final ChessPiece? piece;
  final bool isSelected;
  final bool isValidMove;

  /// Whether the last move started or ended here.
  final bool isLastMove;
  final bool isCheckedKing;
  final bool isFlat;
  final VoidCallback onTap;

  const Square({
    super.key,
    required this.name,
    required this.isLight,
    required this.piece,
    required this.isSelected,
    required this.isValidMove,
    required this.isLastMove,
    required this.isCheckedKing,
    required this.isFlat,
    required this.onTap,
  });

  String get _semanticLabel {
    final piece = this.piece;
    return [
      name,
      piece == null
          ? 'empty'
          : '${piece.isWhite ? 'white' : 'black'} ${piece.type.name}',
      if (isCheckedKing) 'in check',
      if (isLastMove) piece == null ? 'last move from here' : 'last moved',
      if (isValidMove) piece == null ? 'can move here' : 'can be captured',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _semanticLabel,
      button: true,
      selected: isSelected,
      onTap: onTap,
      excludeSemantics: true,
      child: isFlat
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: _buildFlat(),
            )
          : const SizedBox.expand(),
    );
  }

  Widget _buildFlat() {
    return Container(
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: CustomColors.tile(
          isLight: isLight,
          isFlat: true,
          isSelected: isSelected,
          isLastMove: isLastMove,
          isCheckedKing: isCheckedKing,
        ),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isValidMove)
            FractionallySizedBox(
              widthFactor: piece == null ? 0.3 : 0.94,
              heightFactor: piece == null ? 0.3 : 0.94,
              child: TweenAnimationBuilder(
                tween: Tween(begin: 0.4, end: 1.0),
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: piece == null ? CustomColors.cream : null,
                    border: Border.all(color: CustomColors.cream, width: 3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
