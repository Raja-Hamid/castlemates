import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/ui/widgets/piece_icon.dart';
import 'package:material_ui/material_ui.dart';

/// Asks which piece a pawn becomes. Closes with the chosen [ChessPieceType],
/// or null if dismissed.
class PromotionSheet extends StatelessWidget {
  final bool isWhite;

  const PromotionSheet({super.key, required this.isWhite});

  static String _label(ChessPieceType type) =>
      type.name[0].toUpperCase() + type.name.substring(1);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Your pawn becomes a",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final type in ChessGame.promotionChoices)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Material(
                        color: isWhite
                            ? CustomColors.darkTile
                            : CustomColors.lightTile,
                        borderRadius: BorderRadius.circular(18),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.pop(context, type),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
                            child: Column(
                              children: [
                                SizedBox.square(
                                  dimension: 52,
                                  child: PieceIcon(
                                    piece: ChessPiece(
                                      type: type,
                                      isWhite: isWhite,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  child: Text(
                                    _label(type),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge!
                                        .copyWith(
                                          color: isWhite
                                              ? CustomColors.cream
                                              : CustomColors.darkGlaze,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
