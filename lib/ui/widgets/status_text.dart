import 'package:chess/constants/colors.dart';
import 'package:material_ui/material_ui.dart';

/// The headline and the line below it, as large as the room allows. A new
/// headline rolls in from below, as on a scoreboard.
class StatusText extends StatelessWidget {
  final String headline;
  final String detail;

  const StatusText({super.key, required this.headline, required this.detail});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final still = MediaQuery.disableAnimationsOf(context);

    Widget changing(
      String words,
      TextStyle style, {
      required int milliseconds,
      required AnimatedSwitcherTransitionBuilder transition,
    }) => AnimatedSwitcher(
      duration: Duration(milliseconds: still ? 0 : milliseconds),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: transition,
      layoutBuilder: (current, previous) =>
          Stack(children: [...previous, ?current]),
      child: Text(
        words,
        key: ValueKey(words),
        style: style.copyWith(color: CustomColors.cream),
      ),
    );

    return Semantics(
      container: true,
      // Screen readers announce every change.
      liveRegion: true,
      label: '$headline. $detail',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ClipRect(
                    child: changing(
                      headline,
                      text.headlineLarge!,
                      milliseconds: 460,
                      transition: (child, animation) => SlideTransition(
                        position: Tween(
                          begin: Offset(
                            0,
                            child.key == ValueKey(headline) ? 1 : -1,
                          ),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                  ),
                ),
                changing(
                  detail,
                  text.bodyLarge!,
                  milliseconds: 260,
                  transition: (child, animation) =>
                      FadeTransition(opacity: animation, child: child),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
