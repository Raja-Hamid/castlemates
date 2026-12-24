import 'package:chess/game/piece.dart';
import 'package:chess/ui/piece_images.dart';
import 'package:chess/ui/widgets/dead_piece.dart';
import 'package:flutter/material.dart';

/// Shows captured pieces in up to two rows of eight, shrinking them to fit
/// the available space.
class CaptureTray extends StatelessWidget {
  static const int _columns = 8;
  static const int _rows = 2;
  static const double _maxPieceSize = 48;

  final List<ChessPiece> pieces;

  const CaptureTray({super.key, required this.pieces});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final pieceSize = [
        constraints.maxWidth / _columns,
        constraints.maxHeight / _rows,
        _maxPieceSize,
      ].reduce((a, b) => a < b ? a : b);

      return Center(
        child: SizedBox(
          width: pieceSize * _columns,
          height: pieceSize * _rows,
          child: GridView.count(
            crossAxisCount: _columns,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final piece in pieces)
                DeadPiece(
                    imagePath: piece.type.imagePath, isWhite: piece.isWhite),
            ],
          ),
        ),
      );
    });
  }
}
