import 'package:chess/constants/colors.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/ui/piece_images.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Draws a piece as large as its parent allows, with smaller pieces standing
/// on the same baseline as the king. Screen readers skip it, so its parent
/// needs a label.
class PieceIcon extends StatelessWidget {
  final ChessPiece piece;

  const PieceIcon({super.key, required this.piece});

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: piece.type.relativeSize,
      heightFactor: piece.type.relativeSize,
      alignment: Alignment.bottomCenter,
      child: SvgPicture.asset(
        piece.type.imagePath,
        alignment: Alignment.bottomCenter,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(
          piece.isWhite ? CustomColors.cream : CustomColors.darkGlaze,
          BlendMode.srcIn,
        ),
      ),
    );
  }
}
