import 'package:material_ui/material_ui.dart';

/// Fades [child] in and out. While it is not fully there it takes no taps, so
/// that the second tap of a double tap does not land on what comes next.
class Fading extends StatefulWidget {
  final bool isShown;

  /// Keeps the child, and what it remembers, while it cannot be seen.
  final bool keepsChild;
  final Widget child;

  const Fading({
    super.key,
    required this.isShown,
    this.keepsChild = false,
    required this.child,
  });

  @override
  State<Fading> createState() => _FadingState();
}

class _FadingState extends State<Fading> with SingleTickerProviderStateMixin {
  late final _shown = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    reverseDuration: const Duration(milliseconds: 240),
    value: widget.isShown ? 1 : 0,
    // Without animations it still has to wait before it takes taps.
    animationBehavior: AnimationBehavior.preserve,
  );

  /// It fades out as it was, even if what it shows has changed since.
  late Widget _child = widget.child;

  /// It waits for what was there before to go.
  late final _opacity = CurvedAnimation(
    parent: _shown,
    curve: const Interval(0.35, 1, curve: Curves.easeOut),
    reverseCurve: Curves.easeOut,
  );

  @override
  void didUpdateWidget(Fading old) {
    super.didUpdateWidget(old);
    if (widget.isShown || widget.keepsChild) _child = widget.child;
    if (old.isShown == widget.isShown) return;
    if (widget.isShown) {
      _shown.forward();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _shown.value = 0;
    } else {
      _shown.reverse();
    }
  }

  @override
  void dispose() {
    _opacity.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _shown,
      child: _child,
      builder: (_, child) => _shown.isDismissed && !widget.keepsChild
          ? const SizedBox.shrink()
          : IgnorePointer(
              ignoring: !_shown.isCompleted,
              child: ExcludeFocus(
                excluding: !widget.isShown,
                child: ExcludeSemantics(
                  excluding: !widget.isShown,
                  child: Opacity(
                    opacity: still && widget.isShown ? 1 : _opacity.value,
                    child: child,
                  ),
                ),
              ),
            ),
    );
  }
}
