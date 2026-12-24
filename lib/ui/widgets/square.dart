import 'package:chess/constants/colors.dart';
import 'package:chess/ui/widgets/piece.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class Square extends StatelessWidget {
  final bool isWhite;
  final ChessPiece? piece;
  final bool isSelected;
  final bool isValidMove;
  final void Function()? onTap;

  const Square(
      {super.key,
      required this.isWhite,
      required this.piece,
      required this.isSelected,
      required this.onTap,
      required this.isValidMove});

  @override
  Widget build(BuildContext context) {
    Color? squareColor;

    if (isSelected) {
      squareColor = Colors.green;
    } else if (isValidMove) {
      squareColor = Colors.green[300];
    } else {
      squareColor =
          isWhite ? CustomColors.foregroundColor : CustomColors.backgroundColor;
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        color: squareColor,
        margin: EdgeInsets.all(isValidMove ? 8 : 0),
        child: Center(
          child: SizedBox(
              height: 37,
              width: 37,
              child: piece != null
                  ? SvgPicture.asset(
                      piece!.imagePath,
                      colorFilter: ColorFilter.mode(
                          piece!.isWhite ? Colors.white : Colors.black,
                          BlendMode.srcIn),
                    )
                  : null),
        ),
      ),
    );
  }
}
