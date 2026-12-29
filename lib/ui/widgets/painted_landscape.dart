import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:material_ui/material_ui.dart';

/// The country around the board as a picture, for behind the flat board and
/// while the 3D scene is loading.
class PaintedLandscape extends StatelessWidget {
  /// Whether it is day, for White, or night, for Black.
  final bool isDay;

  const PaintedLandscape({super.key, required this.isDay});

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: TweenAnimationBuilder(
        tween: Tween(end: isDay ? 0.0 : 1.0),
        duration: Duration(milliseconds: still ? 0 : 1100),
        curve: Curves.easeInOutCubic,
        builder: (_, night, _) =>
            CustomPaint(size: Size.infinite, painter: _Painter(night)),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  /// From day, 0, to night, 1.
  final double night;

  const _Painter(this.night);

  Color _mix(Color day, Color dark) => Color.lerp(day, dark, night)!;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = min(w, h);
    final horizon = h * 0.42;
    final haze = _mix(CustomColors.dayHaze, CustomColors.nightHaze);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _mix(CustomColors.daySky, CustomColors.nightSky),
            _mix(CustomColors.daySky, CustomColors.nightSky),
            haze,
          ],
          // Even behind the headline, so that it can be read.
          stops: const [0, 0.36, 1],
        ).createShader(Rect.fromLTRB(0, 0, w, horizon)),
    );

    if (night > 0.3) {
      final random = Random(4);
      final paint = Paint()
        ..color = CustomColors.cream.withValues(alpha: (night - 0.3) / 0.7);
      for (var i = 0; i < 70; i++) {
        canvas.drawCircle(
          Offset(random.nextDouble() * w, random.nextDouble() * horizon),
          0.5 + 1.1 * pow(random.nextDouble(), 3),
          paint,
        );
      }
    }

    // One sets behind the hills, and then the other rises there.
    final isMoon = night > 0.5;
    final up = Curves.easeInOut.transform((2 * night - 1).abs());
    final radius = unit * (isMoon ? 0.11 : 0.17);
    canvas.drawCircle(
      Offset(w * 0.3, horizon + radius * 1.4 - up * radius * 2.1),
      radius,
      Paint()..color = isMoon ? CustomColors.cream : CustomColors.sun,
    );

    final ground = _mix(CustomColors.dayGround, CustomColors.nightGround);
    for (var layer = 0; layer < 5; layer++) {
      final near = layer / 4;
      final height = unit * (0.05 + 0.02 * layer);
      double top(double x) {
        final t = x / unit;
        return horizon +
            (h - horizon) * (0.02 + 0.62 * near * near + 0.1 * near) -
            height *
                (0.9 * sin(t * (5.2 - layer * 0.7) + layer * 2.3 + 0.8) +
                    0.5 * sin(t * (9.1 - layer) + layer * 1.1));
      }

      final color = Color.lerp(haze, ground, 0.3 + 0.7 * near)!;
      if (layer == 2) _castle(canvas, Offset(w * 0.74, top(w * 0.74)), unit);
      final hill = Path()..moveTo(0, h);
      for (var x = 0.0; x < w + 8; x += 8) {
        hill.lineTo(x, top(x));
      }
      hill
        ..lineTo(w + 8, h)
        ..close();
      // Darker towards the foot, where the next hill begins.
      canvas.drawPath(
        hill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, Color.lerp(color, Colors.black, 0.16)!],
          ).createShader(Rect.fromLTWH(0, horizon - height, w, h * 0.4)),
      );
      if (layer > 0) _trees(canvas, layer, w, unit, top);
    }
  }

  void _trees(
    Canvas canvas,
    int layer,
    double w,
    double unit,
    double Function(double x) top,
  ) {
    final random = Random(20 + layer);
    final paint = Paint()
      ..color = Color.lerp(
        _mix(CustomColors.dayGround, CustomColors.nightGround),
        _mix(CustomColors.dayLeaves, CustomColors.nightLeaves),
        0.35 + 0.15 * layer,
      )!;
    final size = unit * (0.022 + 0.012 * layer);
    for (var x = 0.0; x < w; x += size * 0.9) {
      final wood = sin(x / unit * 7 + layer * 2);
      if (random.nextDouble() > wood * 0.9) continue;
      final tall = size * (1.1 + random.nextDouble() * 0.9);
      final foot = top(x) + size * 0.2;
      canvas.drawPath(
        Path()
          ..moveTo(x - tall * 0.2, foot)
          ..quadraticBezierTo(
            x - tall * 0.14,
            foot - tall * 0.6,
            x,
            foot - tall,
          )
          ..quadraticBezierTo(
            x + tall * 0.14,
            foot - tall * 0.6,
            x + tall * 0.2,
            foot,
          )
          ..close(),
        paint,
      );
    }
  }

  /// [foot] is where its middle meets the hill.
  void _castle(Canvas canvas, Offset foot, double unit) {
    final u = unit * 0.016;
    final wall = Paint()
      ..color = _mix(CustomColors.darkGlaze, CustomColors.nightLeaves);
    final roof = Paint()..color = CustomColors.roof;
    final window = Paint()
      ..color = Color.lerp(CustomColors.roof, CustomColors.lamp, night)!;
    Rect box(double left, double top, double right, double bottom) =>
        Rect.fromLTRB(
          foot.dx + left * u,
          foot.dy - top * u,
          foot.dx + right * u,
          foot.dy - bottom * u,
        );

    canvas.drawRect(box(-4, 4, 4, -5), wall);
    for (var x = -3.6; x < 3.6; x += 1.6) {
      canvas.drawRect(box(x, 4.9, x + 0.8, 3.9), wall);
    }
    for (final (x, half, height) in const [
      (-4.6, 1.2, 6.0),
      (4.6, 1.2, 6.6),
      (0.8, 1.5, 9.5),
    ]) {
      canvas
        ..drawRect(box(x - half, height, x + half, -5), wall)
        ..drawPath(
          Path()..addPolygon([
            box(x - half * 1.35, height, 0, 0).topLeft,
            box(x, height + half * 2.6, 0, 0).topLeft,
            box(x + half * 1.35, height, 0, 0).topLeft,
          ], true),
          roof,
        )
        ..drawRect(box(x - 0.3, height - 1.2, x + 0.3, height - 2.4), window);
    }
  }

  @override
  bool shouldRepaint(_Painter old) => old.night != night;
}
