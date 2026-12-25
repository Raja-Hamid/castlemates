import 'package:chess/constants/colors.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/ui/widgets/piece_icon.dart';
import 'package:material_ui/material_ui.dart';

class Square extends StatelessWidget {
  /// The algebraic name, e.g. "e4", read out by screen readers.
  final String name;
  final bool isWhite;
  final ChessPiece? piece;
  final bool isSelected;
  final bool isValidMove;

  /// Whether the last move started or ended here.
  final bool isLastMove;
  final bool isCheckedKing;
  final VoidCallback onTap;

  const Square({
    super.key,
    required this.name,
    required this.isWhite,
    required this.piece,
    required this.isSelected,
    required this.isValidMove,
    required this.isLastMove,
    required this.isCheckedKing,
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

  Color get _color {
    if (isCheckedKing) return CustomColors.checkedKing;
    if (isSelected) return CustomColors.selectedSquare;
    if (isLastMove) {
      return isWhite ? CustomColors.lastMoveLight : CustomColors.lastMoveDark;
    }
    return isWhite ? CustomColors.lightSquare : CustomColors.darkSquare;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _semanticLabel,
      button: true,
      selected: isSelected,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: _color,
            border: isSelected
                ? Border.all(color: Colors.white, width: 3)
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (isValidMove && piece != null) const _CaptureMarker(),
              if (piece != null)
                FractionallySizedBox(
                  widthFactor: 0.76,
                  heightFactor: 0.76,
                  child: PieceIcon(piece: piece!),
                ),
              if (isValidMove && piece == null) const _MoveMarker(),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dot on an empty square the selected piece can move to.
class _MoveMarker extends StatelessWidget {
  const _MoveMarker();

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: 0.36,
      heightFactor: 0.36,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: CustomColors.moveMarker,
          border: Border.all(color: Colors.white, width: 2),
        ),
      ),
    );
  }
}

/// A frame around a piece the selected piece can capture.
class _CaptureMarker extends StatelessWidget {
  const _CaptureMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: CustomColors.moveMarker, width: 3),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
