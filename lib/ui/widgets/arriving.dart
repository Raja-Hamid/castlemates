import 'package:material_ui/material_ui.dart';

/// Rises into place after [delay], given as a part of [duration].
///
/// It takes no taps until it can be seen, so that a tap meant for what was
/// there before does not land on it.
class Arriving extends StatelessWidget {
  final Duration duration;
  final double delay;
  final Widget child;

  const Arriving({
    super.key,
    required this.duration,
    this.delay = 0,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final curve = Interval(delay, 1, curve: Curves.easeOutCubic);
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      builder: (_, time, child) {
        final t = still ? 1.0 : curve.transform(time);
        return IgnorePointer(
          ignoring: time < 0.8,
          child: Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 24 * (1 - t)),
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}
