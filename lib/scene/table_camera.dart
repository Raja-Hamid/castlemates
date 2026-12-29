import 'dart:math';

import 'package:chess/game/chess_game.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Where the middle of a square is on the table. White sits at +z.
vm.Vector3 squareCentre(BoardSquare square, {double height = 0}) =>
    vm.Vector3(square.column - 3.5, height, square.row - 3.5);

/// Looks at the board from one player's chair, from far enough away that the
/// board and the captured pieces fit between the controls.
class TableCamera {
  /// How steeply a player looks down at the board.
  static const chair = 1.08;

  /// How it looks across the board from the main menu: low, with the sky
  /// above the hills.
  static const menu = 0.115;

  static const _fieldOfView = 26 * pi / 180;

  /// 0 is white's chair and 1 is black's.
  double turn = 0;

  /// How steeply the camera looks down, in radians.
  double pitch;

  Size size;
  EdgeInsets insets;

  TableCamera({
    this.pitch = chair,
    this.size = const Size(400, 800),
    this.insets = EdgeInsets.zero,
  });

  Size2D get _view => Size2D(size.width, size.height);

  PerspectiveCamera get camera {
    final yaw = turn * pi;
    final away = vm.Vector3(
      sin(yaw) * cos(pitch),
      sin(pitch),
      cos(yaw) * cos(pitch),
    );
    final up = vm.Vector3(
      -sin(yaw) * sin(pitch),
      cos(pitch),
      -cos(yaw) * sin(pitch),
    );

    final side = vm.Vector3(cos(yaw), 0, -sin(yaw));

    // What must stay in view. These stand still while the camera turns, so it
    // steps back to clear the corners of the board on its way round.
    final corners = [
      for (final x in const [-1.0, 1.0])
        for (final z in const [-1.0, 1.0]) ...[
          vm.Vector3(4.2 * x, 0, 5.1 * z),
          vm.Vector3(3.8 * x, 1.4, 3.5 * z),
          // The captured pieces in front of each player.
          vm.Vector3(3.9 * x, 0.35, 5.4 * z),
        ],
    ];

    final room = Rect.fromLTRB(
      insets.left,
      insets.top,
      max(insets.left + 1, size.width - insets.right),
      max(insets.top + 1, size.height - insets.bottom),
    );

    PerspectiveCamera at(double distance, vm.Vector3 target) =>
        PerspectiveCamera(
          fovRadiansY: _fieldOfView,
          position: target + away * distance,
          target: target,
          up: up,
        );

    Rect bounds(Camera camera) {
      var left = double.infinity, top = double.infinity;
      var right = -double.infinity, bottom = -double.infinity;
      for (final corner in corners) {
        final p = camera.worldToScreen(corner, _view);
        if (p == null) return Rect.largest;
        left = min(left, p.x);
        right = max(right, p.x);
        top = min(top, p.y);
        bottom = max(bottom, p.y);
      }
      return Rect.fromLTRB(left, top, right, bottom);
    }

    // Slide and step back until the board sits in the middle of the room.
    var target = vm.Vector3.zero();
    var distance = 24.0;
    for (var i = 0; i < 12; i++) {
      final seen = bounds(at(distance, target));
      if (seen == Rect.largest) {
        distance *= 1.5;
        continue;
      }
      distance *= max(seen.width / room.width, seen.height / room.height);
      final perPixel = 2 * distance * tan(_fieldOfView / 2) / size.height;
      final off = seen.center - room.center;
      target += side * (off.dx * perPixel) - up * (off.dy * perPixel);
    }
    return at(distance, target);
  }

  /// The part of the view that each tile takes up.
  Iterable<(BoardSquare, Rect)> squareRects() sync* {
    final camera = this.camera;
    for (var row = 0; row < 8; row++) {
      for (var column = 0; column < 8; column++) {
        final square = (row: row, column: column);
        final centre = squareCentre(square);
        // The middles of the four sides, so neighbours do not overlap.
        final points = [
          for (final (x, z) in const [
            (-0.5, 0.0),
            (0.5, 0.0),
            (0.0, -0.5),
            (0.0, 0.5),
          ])
            camera.worldToScreen(centre + vm.Vector3(x, 0, z), _view)!,
        ];
        yield (
          square,
          Rect.fromLTRB(
            points.map((p) => p.x).reduce(min),
            points.map((p) => p.y).reduce(min),
            points.map((p) => p.x).reduce(max),
            points.map((p) => p.y).reduce(max),
          ),
        );
      }
    }
  }

  /// The point of the view where [point] is seen.
  Offset? project(vm.Vector3 point) {
    final p = camera.worldToScreen(point, _view);
    return p == null ? null : Offset(p.x, p.y);
  }

  vm.Ray rayThrough(Offset point) =>
      camera.screenPointToRay(vm.Vector2(point.dx, point.dy), _view);
}
