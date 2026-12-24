import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/ui/piece_images.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Asks which piece a pawn becomes. Closes with the chosen [ChessPieceType],
/// or null if dismissed.
class PromotionDialog extends StatelessWidget {
  final bool isWhite;

  const PromotionDialog({super.key, required this.isWhite});

  static String _label(ChessPieceType type) =>
      type.name[0].toUpperCase() + type.name.substring(1);

  @override
  Widget build(BuildContext context) {
    // Larger text would push the choices off small screens.
    return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: AlertDialog(
          scrollable: true,
          title: const Text("Promote pawn to"),
          content: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in ChessGame.promotionChoices)
                IconButton(
                  tooltip: _label(type),
                  onPressed: () => Navigator.pop(context, type),
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(48),
                    backgroundColor: isWhite
                        ? CustomColors.backgroundColor
                        : CustomColors.foregroundColor,
                  ),
                  icon: SvgPicture.asset(
                    type.imagePath,
                    width: 32,
                    height: 32,
                    colorFilter: ColorFilter.mode(
                        isWhite ? Colors.white : Colors.black, BlendMode.srcIn),
                  ),
                ),
            ],
          ),
        ));
  }
}
