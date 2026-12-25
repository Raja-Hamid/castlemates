import 'dart:math';
import 'dart:typed_data';

import 'package:chess/game/piece.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';

/// Reads the six pieces made by `tool/sculpt_pieces.py`.
Future<Map<ChessPieceType, Geometry>> loadPieceShapes() async {
  final data = await rootBundle.load('assets/models/pieces.bin');
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  // A copy, because the lists below must start on a multiple of four.
  final buffer = Uint8List.fromList(bytes).buffer;

  var offset = 0;
  Float32List floats(int count) {
    final list = buffer.asFloat32List(offset, count);
    offset += count * 4;
    return list;
  }

  return {
    for (final type in ChessPieceType.values)
      type: () {
        final sizes = buffer.asUint32List(offset, 2);
        offset += 8;
        final positions = floats(sizes[0] * 3);
        final normals = floats(sizes[0] * 3);
        final indices = buffer.asUint32List(offset, sizes[1]);
        offset += sizes[1] * 4;
        return MeshGeometry.fromArrays(
          positions: positions,
          normals: normals,
          indices: indices,
        );
      }(),
  };
}

/// A box with rounded edges, centred on x and z, with its top at y = 0.
Geometry roundedSlab({
  required double width,
  required double height,
  required double radius,
}) {
  const curve = 5;
  List<double> steps(double half) => [
    for (var i = 0; i <= curve; i++) -half + radius * i / curve,
    for (var i = 0; i <= curve; i++) half - radius + radius * i / curve,
  ];

  final half = [width / 2, height / 2, width / 2];
  final positions = <double>[], normals = <double>[], indices = <int>[];

  for (var axis = 0; axis < 3; axis++) {
    final u = (axis + 1) % 3, v = (axis + 2) % 3;
    final us = steps(half[u]), vs = steps(half[v]);
    for (final side in const [-1, 1]) {
      final first = positions.length ~/ 3;
      for (final a in us) {
        for (final b in vs) {
          final point = List.filled(3, 0.0);
          point[axis] = side * half[axis];
          point[u] = a;
          point[v] = b;
          // Push the point onto a sphere around the nearest inner corner.
          final core = [
            for (var k = 0; k < 3; k++)
              point[k].clamp(radius - half[k], half[k] - radius),
          ];
          final out = [for (var k = 0; k < 3; k++) point[k] - core[k]];
          final length = sqrt(out.fold(0.0, (sum, k) => sum + k * k));
          for (var k = 0; k < 3; k++) {
            final normal = out[k] / length;
            normals.add(normal);
            positions.add(core[k] + normal * radius - (k == 1 ? half[1] : 0));
          }
        }
      }
      for (var i = 0; i + 1 < us.length; i++) {
        for (var j = 0; j + 1 < vs.length; j++) {
          final a = first + i * vs.length + j;
          final b = a + vs.length;
          indices.addAll(
            side > 0
                ? [a, b, b + 1, a, b + 1, a + 1]
                : [a, b + 1, b, a, a + 1, b + 1],
          );
        }
      }
    }
  }

  return MeshGeometry.fromArrays(
    positions: Float32List.fromList(positions),
    normals: Float32List.fromList(normals),
    indices: indices,
  );
}
