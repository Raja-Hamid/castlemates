import 'package:chess/constants/colors.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [sheet] on a card at the bottom, within reach of the thumb.
///
/// [onClosed] is called once the card has gone, a moment after the choice.
Future<T?> showSheetCard<T>(
  BuildContext context,
  Widget sheet, {
  required VoidCallback onClosed,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  final navigator = Navigator.of(context);
  final route = ModalBottomSheetRoute<T>(
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ),
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    backgroundColor: Colors.transparent,
    elevation: 0,
    // The board stays visible: a choice is about what is on it.
    modalBarrierColor: Colors.black.withValues(alpha: 0.28),
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 480),
    sheetAnimationStyle: reduceMotion
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            curve: Curves.easeOutCubic,
            duration: Duration(milliseconds: 340),
            reverseDuration: Duration(milliseconds: 220),
          ),
    builder: (_) => MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: SafeArea(
        minimum: const EdgeInsets.all(10),
        child: Material(
          color: CustomColors.cream,
          borderRadius: BorderRadius.circular(32),
          clipBehavior: Clip.antiAlias,
          child: AnimatedSize(
            duration: Duration(milliseconds: reduceMotion ? 1 : 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: sheet,
            ),
          ),
        ),
      ),
    ),
  );
  route.completed.whenComplete(onClosed);
  return navigator.push(route);
}
