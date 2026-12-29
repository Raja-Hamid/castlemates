import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:chess/constants/colors.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// How high the table stands above the lowest ground.
const _table = -0.62;

double _ramp(double value, double from, double to) {
  final t = ((value - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// The ground at a point: level around the board, then rolling hills.
///
/// It stays low on White's side, where the camera of the main menu is.
double groundAt(double x, double z) {
  final dx = max(0.0, x.abs() - 4.7), dz = max(0.0, z.abs() - 5.8);
  final away = sqrt(dx * dx + dz * dz);
  final near =
      0.75 +
      0.7 * sin(x * 0.62 + 0.9) * cos(z * 0.55 - 0.5) +
      0.45 * sin(x * 0.31 - z * 0.43 + 2.1);
  // Ridges one behind the other, higher the further away.
  final ridges =
      1.5 +
      1.3 * sin(z * 0.2 + 1.7 * sin(x * 0.075 + 0.8)) +
      0.7 * sin(x * 0.16 + z * 0.05 + 1.9) +
      0.45 * sin(x * 0.29 - z * 0.11);
  final front = _ramp(z, 2, 14);
  return _table +
      near * _ramp(away, 0.4, 3.6) * (1 - 0.5 * front) +
      ridges *
          (_ramp(away, 6, 30) + _ramp(away, 25, 110) * 1.3) *
          (1 - 0.97 * front);
}

/// The country around the board: hills, trees, a castle for each player, and
/// a sky. It is day while White plays and night while Black does.
class Landscape {
  final Scene _scene;
  final Geometry _tower;

  final _ground = _clay();
  final _leaves = _clay();
  final _whiteWall = _clay()..setBaseColor(CustomColors.cream.toRgba());
  final _blackWall = _clay()..setBaseColor(CustomColors.darkGlaze.toRgba());
  final _whiteRoof = _clay()..setBaseColor(CustomColors.persimmon.toRgba());
  final _blackRoof = _clay()..setBaseColor(CustomColors.roof.toRgba());
  final _window = _clay();
  final _disc = UnlitMaterial();
  final _star = UnlitMaterial()..alphaMode = AlphaMode.blend;
  final _sky = GradientSkySource(sunColor: vm.Vector3.zero());

  late final Node _discNode, _stars, _front;

  /// [tower] is the rook, which the castles are built from.
  Landscape(this._scene, this._tower) {
    _scene.skybox = Skybox(_sky);
    _scene.fog
      ..enabled = true
      ..mode = FogMode.linear
      ..start = 58
      ..end = 165
      ..maxOpacity = 0.8
      // The sun, the moon and the stars are not in the haze.
      ..cutoffDistance = 260;

    _scene.add(
      Node(mesh: Mesh(_hills(), _ground))
        ..shadowCastingMode = ShadowCastingMode.off,
    );
    _front = Node();
    _scene.add(_front);

    const black = (x: 2.2, z: -7.1), white = (x: -2.2, z: 7.1);
    _scene.add(
      _castle(_blackWall, _blackRoof)
        ..position = vm.Vector3(black.x, groundAt(black.x, black.z), black.z),
    );
    _front.add(
      _castle(_whiteWall, _whiteRoof)
        ..position = vm.Vector3(white.x, groundAt(white.x, white.z), white.z)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), pi),
    );
    _plantTrees([black, white]);

    _discNode = Node(
      mesh: Mesh(SphereGeometry(radius: 6.8, segments: 64, rings: 32), _disc),
    )..shadowCastingMode = ShadowCastingMode.off;
    _scene.add(_discNode);
    _stars = _makeStars();
    _scene.add(_stars);
  }

  static PhysicallyBasedMaterial _clay() => PhysicallyBasedMaterial()
    ..metallicFactor = 0
    ..roughnessFactor = 0.85;

  /// What stands between the main menu's camera and the board comes out of the
  /// ground as the camera rises, from 0 to 1.
  set risen(double value) {
    _front
      ..visible = value > 0.3
      ..scale = vm.Vector3(1, max(0.001, _ramp(value, 0.3, 0.95)), 1);
  }

  /// Puts the sun and the moon where the main menu's camera sees them low over
  /// the hills. [ray] leads there from the camera, but for the height.
  void aimSky(vm.Ray ray) {
    final way = vm.Vector2(ray.direction.x, ray.direction.z)..normalize();
    _discAt = vm.Vector2(ray.origin.x, ray.origin.z) + way * 280;
    _placeDisc();
  }

  vm.Vector2 _discAt = vm.Vector2(0, -280);

  /// How far the sun or the moon has come up, from 0 to 1.
  double _up = 1;

  void _placeDisc() =>
      _discNode.position = vm.Vector3(_discAt.x, -16 + 24.5 * _up, _discAt.y);

  /// Colours everything for a time between day, 0, and night, 1.
  void paint(double night) {
    Color mix(Color day, Color dark) => Color.lerp(day, dark, night)!;
    vm.Vector3 linear(Color color) => color.toRgba().toLinearRgb();

    _ground.setBaseColor(
      mix(CustomColors.dayGround, CustomColors.nightGround).toRgba(),
    );
    _leaves.setBaseColor(
      mix(CustomColors.dayLeaves, CustomColors.nightLeaves).toRgba(),
    );
    final horizon = linear(mix(CustomColors.dayHaze, CustomColors.nightHaze));
    final sky = linear(mix(CustomColors.daySky, CustomColors.nightSky));
    _sky
      // Only a strip above the hills is ever seen, so the colour of the sky
      // must be reached there and not straight up.
      ..zenithColor = horizon + (sky - horizon) * 2.7
      ..horizonColor = horizon
      ..groundColor = horizon;
    _scene.fog.color = horizon;

    // The windows are lit at dusk.
    final lit = _ramp(night, 0.35, 0.9);
    _window
      ..setBaseColor(
        Color.lerp(CustomColors.darkGlaze, CustomColors.lamp, lit)!.toRgba(),
      )
      ..setEmissiveColor(CustomColors.lamp.toRgba())
      ..emissiveStrength = 1.6 * lit;

    // The sun goes down behind the hills, and the moon comes up there.
    final isMoon = night > 0.5;
    _up = _ramp((2 * night - 1).abs(), 0, 1);
    _disc.setBaseColor(
      (isMoon ? CustomColors.cream : CustomColors.sun).toRgba(),
    );
    _discNode.scale = vm.Vector3.all(isMoon ? 0.8 : 1);
    _placeDisc();

    _stars.visible = night > 0.3;
    _star.baseColorFactor = CustomColors.cream.toRgba().toLinearRgba()
      ..w = 0.9 * _ramp(night, 0.3, 1);
  }

  static Geometry _hills() {
    const steps = 176, reach = 170.0, fine = 26.0;
    // Close together near the board, and further apart where it is hazy.
    double at(int i) {
      final u = 2 * i / steps - 1;
      return fine * u + (reach - fine) * u * u * u;
    }

    const side = steps + 1;
    final positions = Float32List(side * side * 3);
    final normals = Float32List(side * side * 3);
    final colors = Float32List(side * side * 4);
    for (var row = 0; row < side; row++) {
      for (var column = 0; column < side; column++) {
        final i = row * side + column;
        final x = at(column), z = at(row);
        final y = groundAt(x, z);
        positions.setAll(i * 3, [x, y, z]);
        final slopeX = groundAt(x - 0.1, z) - groundAt(x + 0.1, z);
        final slopeZ = groundAt(x, z - 0.1) - groundAt(x, z + 0.1);
        final normal = vm.Vector3(slopeX, 0.2, slopeZ)..normalize();
        normals.setAll(i * 3, normal.storage);
        // Paler on the hilltops.
        final tone =
            0.8 +
            0.32 * _ramp(y, _table, 1.1) +
            0.2 * _ramp(y, 1.1, 7) -
            0.25 * _ramp(slopeZ, 0, 0.12) * _ramp(-z, 10, 30);
        colors.setAll(i * 4, [tone, tone, tone, 1]);
      }
    }
    final indices = <int>[];
    for (var row = 0; row < steps; row++) {
      for (var column = 0; column < steps; column++) {
        final a = row * side + column, b = a + side;
        indices.addAll([a, b, a + 1, a + 1, b, b + 1]);
      }
    }
    return MeshGeometry.fromArrays(
      positions: positions,
      normals: normals,
      colors: colors,
      indices: indices,
    );
  }

  /// Two rooks with a gate between them, and a keep behind.
  Node _castle(Material wall, Material roof) {
    final castle = Node()..scale = vm.Vector3.all(0.8);
    void add(Geometry shape, Material material, double x, double y, double z) =>
        castle.add(
          Node(mesh: Mesh(shape, material))..position = vm.Vector3(x, y, z),
        );
    void turret(double x, double z, double radius, double height) {
      add(
        CylinderGeometry(
          bottomRadius: radius * 1.08,
          topRadius: radius,
          height: height + 0.6,
          radialSegments: 28,
        ),
        wall,
        x,
        height / 2 - 0.3,
        z,
      );
      add(
        CylinderGeometry(
          bottomRadius: radius * 1.42,
          topRadius: 0,
          height: radius * 2.5,
          radialSegments: 28,
        ),
        roof,
        x,
        height + radius * 1.25,
        z,
      );
    }

    for (final side in const [-1.0, 1.0]) {
      castle.add(
        Node(mesh: Mesh(_tower, wall))
          ..position = vm.Vector3(0.82 * side, -0.1, 0.1)
          ..scale = vm.Vector3.all(1.25),
      );
    }
    add(CuboidGeometry(vm.Vector3(1.5, 1.15, 0.26)), wall, 0, 0.1, 0);
    for (var i = 0; i < 4; i++) {
      add(
        CuboidGeometry(vm.Vector3(0.14, 0.14, 0.26)),
        wall,
        -0.42 + 0.28 * i,
        0.74,
        0,
      );
    }
    add(CuboidGeometry(vm.Vector3(0.32, 0.42, 0.05)), _window, 0, 0.2, 0.13);
    turret(0.12, -0.75, 0.42, 1.65);
    turret(-0.62, -0.7, 0.25, 1.2);
    for (final (x, y, z) in const [
      (0.12, 1.32, -0.32),
      (-0.62, 0.96, -0.44),
      (-0.05, 0.98, -0.34),
    ]) {
      add(CuboidGeometry(vm.Vector3(0.1, 0.18, 0.06)), _window, x, y, z);
    }
    return castle;
  }

  void _plantTrees(List<({double x, double z})> castles) {
    final random = Random(11);
    InstancedMesh wood() => InstancedMesh(
      // A cypress: a slim cone, a little of it under the ground.
      geometry: CylinderGeometry(
        bottomRadius: 0.2,
        topRadius: 0,
        height: 1,
        radialSegments: 14,
      ),
      material: _leaves,
    );
    final trees = wood(), frontTrees = wood();
    for (var i = 0; i < 900; i++) {
      final isNear = i < 150;
      final x = (random.nextDouble() - 0.5) * (isNear ? 24 : 110);
      final z = isNear
          ? (random.nextDouble() - 0.5) * 30
          : 12 - random.nextDouble() * 90;
      final size = (isNear ? 0.6 : 0.9) + 0.6 * random.nextDouble();
      // In small woods, with clearings between them.
      if (sin(x * 0.7 + 1) * cos(z * 0.55) + 0.35 * sin(z * 1.3) < 0.12) {
        continue;
      }
      if (x.abs() < 5.4 && z.abs() < 6.5) continue;
      if (castles.any((c) => (c.x - x).abs() < 1.6 && (c.z - z).abs() < 1.6)) {
        continue;
      }
      final transform = vm.Matrix4.translation(
        vm.Vector3(x, groundAt(x, z) + 0.44 * size, z),
      )..scaleByVector3(vm.Vector3(size, size, size));
      (z > 3 ? frontTrees : trees).addInstance(transform);
    }
    _scene.add(Node()..addComponent(InstancedMeshComponent(trees)));
    _front.add(Node()..addComponent(InstancedMeshComponent(frontTrees)));
  }

  Node _makeStars() {
    final random = Random(4);
    final stars = InstancedMesh(
      geometry: SphereGeometry(radius: 0.5, segments: 8, rings: 6),
      material: _star,
    );
    for (var i = 0; i < 170; i++) {
      final angle = (random.nextDouble() - 0.5) * 2.4;
      final size = 0.35 + 0.75 * pow(random.nextDouble(), 3);
      stars.addInstance(
        vm.Matrix4.translation(
          vm.Vector3(
            300 * sin(angle),
            22 + 95 * random.nextDouble(),
            -300 * cos(angle),
          ),
        )..scaleByVector3(vm.Vector3.all(size)),
      );
    }
    return Node()
      ..shadowCastingMode = ShadowCastingMode.off
      ..addComponent(InstancedMeshComponent(stars));
  }
}
