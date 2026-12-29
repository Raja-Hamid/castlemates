import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/scene/landscape.dart';
import 'package:chess/scene/shapes.dart';
import 'package:chess/scene/table_camera.dart';
import 'package:chess/sound/table_sounds.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

final _glazed = FmatMaterial.define(
  PhysicallyBasedMaterial.source,
  features: const {PhysicallyBasedFeature.clearcoat},
);

PhysicallyBasedMaterial _glaze(
  Color color, {
  double roughness = 0.5,
  double gloss = 1,
}) => PhysicallyBasedMaterial(definition: _glazed)
  ..setBaseColor(color.toRgba())
  ..metallicFactor = 0
  ..roughnessFactor = roughness
  ..clearcoat = gloss
  ..clearcoatRoughness = 0.12;

extension on Color {
  vm.Vector4 get linear => toRgba().toLinearRgba();
}

/// The board and the pieces on their table, in 3D.
///
/// [show] is given a position and moves every piece to where it belongs, so
/// moves, captures, castling, undo and new games need no code of their own.
class TableScene {
  final Scene scene = Scene();

  final Map<ChessPieceType, Geometry> _shapes;
  final _white = _glaze(CustomColors.cream);
  final _black = _glaze(CustomColors.darkGlaze);
  late final _landscape = Landscape(scene, _shapes[ChessPieceType.rook]!);
  late final InstancedMesh _tiles;
  final _pieces = <_Piece>[];
  final _markers = <BoardSquare, Node>{};
  late final Geometry _dot, _ring;
  final _marker = _glaze(CustomColors.cream);

  /// Seconds since the markers were laid out, and where from.
  double _markerTime = 1;
  BoardSquare? _markersFrom;

  /// The time around the board, from day, 0, to night, 1, and how far it has
  /// come on its way there.
  double _night = 0, _nightFrom = 0, _nightTo = 0;
  double _nightTime = 1;

  /// Called at the moment something is heard.
  void Function(TableSound sound)? onSound;

  /// False draws every change at once, for people who asked for less motion.
  bool animate = true;

  TableScene._(this._shapes, EnvironmentMap studio) {
    scene.add(
      Node(
        mesh: Mesh(
          roundedSlab(width: 8.5, height: 0.5, radius: 0.16),
          _glaze(CustomColors.board),
        ),
      )..position = vm.Vector3(0, -0.12, 0),
    );

    _tiles = InstancedMesh(
      geometry: roundedSlab(width: 0.965, height: 0.2, radius: 0.045),
      material: _glaze(const Color(0xFFFFFFFF), roughness: 0.7, gloss: 0.35),
    );
    for (var i = 0; i < 64; i++) {
      _tiles.addInstance(
        vm.Matrix4.translation(squareCentre((row: i ~/ 8, column: i % 8))),
        color: _tileColor(i).linear,
      );
    }
    scene.add(Node()..addComponent(InstancedMeshComponent(_tiles)));

    _dot = CylinderGeometry(
      bottomRadius: 0.17,
      topRadius: 0.15,
      height: 0.06,
      radialSegments: 40,
    );
    _ring = TorusGeometry(radius: 0.43, tubeRadius: 0.035, radialSegments: 48);

    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(0.62, -1, 0.34),
      color: vm.Vector3(1, 0.94, 0.86),
      intensity: 2.7,
      castsShadow: true,
      shadowSoftness: 0.3,
      shadowMaxDistance: 60,
      shadowCascadeCount: 1,
      shadowMapResolution: 2048,
      shadowFilter: DirectionalShadowFilter.pcss,
      angularRadius: 0.035,
    );
    scene
      ..environment = studio
      ..environmentIntensity = 1;
    scene.postProcess.vignette
      ..enabled = true
      ..intensity = 0.35
      ..radius = 0.9
      ..smoothness = 0.8;
    scene.ambientOcclusion
      ..enabled = true
      ..radius = 0.45
      ..intensity = 1.1;
    _paint(_night);
  }

  static Future<TableScene> load() async {
    FlutterScene.ensureInitialized();
    await Scene.initializeStaticResources();
    return TableScene._(await loadPieceShapes(), await _studio());
  }

  /// A dim room with two softboxes and a window strip, for the glaze to
  /// reflect: the lighting of a product photo.
  static Future<EnvironmentMap> _studio() {
    const width = 128, height = 64;
    final pixels = Float32List(width * height * 4);
    double box(double value, double centre, double half) =>
        1 - _smooth((((value - centre).abs() - half) / 0.03).clamp(0.0, 1.0));
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final u = x / width, v = y / height;
        final light =
            0.10 +
            0.16 * (1 - v) +
            8 * box(u, 0.18, 0.05) * box(v, 0.26, 0.07) +
            4 * box(u, 0.66, 0.07) * box(v, 0.24, 0.05) +
            3 * box(u, 0.43, 0.012) * box(v, 0.30, 0.16);
        final i = (y * width + x) * 4;
        pixels[i] = light;
        pixels[i + 1] = light * 0.95;
        pixels[i + 2] = light * 0.9;
        pixels[i + 3] = 1;
      }
    }
    return EnvironmentMap.fromEquirectHdr(
      linearPixels: pixels,
      width: width,
      height: height,
    );
  }

  static Color _tileColor(int i) =>
      CustomColors.tile(isLight: (i ~/ 8 + i % 8).isEven);

  void _paint(double night) {
    _night = night;
    _landscape.paint(night);
    // Moonlight is cooler, but still bright enough to play by.
    scene.directionalLight!
      ..color = vm.Vector3(
        1 - 0.08 * night,
        0.94 - 0.06 * night,
        0.86 + 0.14 * night,
      )
      ..intensity = 2.7 - 0.3 * night;
  }

  /// How far the camera has come from the main menu, 0, to a chair, 1.
  set risen(double value) => _landscape.risen = value;

  /// Shadows are drawn this far and a little further. They would be coarser if
  /// they always reached as far as the main menu needs.
  set cameraDistance(double value) =>
      scene.directionalLight!.shadowMaxDistance = value * 1.1 + 15;

  /// See [Landscape.aimSky].
  void aimSky(vm.Ray ray) => _landscape.aimSky(ray);

  /// Whether something is still moving, and more frames are needed.
  bool get isMoving => _nightTime < 1 || _markerTime < 1 || piecesMoving;

  bool get piecesMoving => _pieces.any((piece) => piece.isMoving);

  /// The square meant by a tap along [ray].
  ///
  /// Tall pieces cover part of the square behind them. A square the selected
  /// piece can move to comes first, then the piece whose middle is nearest to
  /// the finger, if it can be moved or captured, then the tile under it.
  static BoardSquare? squareAt(
    vm.Ray ray,
    ChessGame game,
    List<BoardSquare> moves,
  ) {
    final onBoard =
        ray.origin - ray.direction * (ray.origin.y / ray.direction.y);
    final row = (onBoard.z + 4).floor(), column = (onBoard.x + 4).floor();
    final tile = row >= 0 && row < 8 && column >= 0 && column < 8
        ? (row: row, column: column)
        : null;
    if (moves.contains(tile)) return tile;

    final along = ray.direction.normalized();
    var nearest = double.infinity;
    BoardSquare? touched;
    for (var i = 0; i < 64; i++) {
      final square = (row: i ~/ 8, column: i % 8);
      final piece = game.pieceAt(square);
      if (piece == null) continue;
      if (piece.isWhite != game.isWhiteTurn && !moves.contains(square)) {
        continue;
      }
      final height = heightOf(piece.type);
      final middle = squareCentre(square, height: height / 2);
      final distance = (middle - ray.origin).cross(along).length;
      if (distance < nearest && distance < 0.28 + height * 0.25) {
        nearest = distance;
        touched = square;
      }
    }
    return touched ?? tile;
  }

  static double heightOf(ChessPieceType type) => switch (type) {
    ChessPieceType.pawn => 0.82,
    ChessPieceType.rook => 0.96,
    ChessPieceType.bishop => 1.16,
    ChessPieceType.knight => 1.25,
    ChessPieceType.queen => 1.33,
    ChessPieceType.king => 1.58,
  };

  void show(ChessGame game, {bool immediately = false}) {
    final places = <_Place>[
      for (var i = 0; i < 64; i++)
        if (game.pieceAt((row: i ~/ 8, column: i % 8)) case final piece?)
          _Place.square(piece.type, piece.isWhite, (
            row: i ~/ 8,
            column: i % 8,
          )),
      for (final white in const [true, false])
        for (final (i, piece) in game.capturedPieces(white: white).indexed)
          _Place.beside(piece.type, white, i),
    ];
    final jump = immediately || !animate;
    for (final piece in _pieces) {
      piece.calmDown();
    }

    // Pieces that are already where they should be stay there. The others go
    // to the nearest free place for a piece of their kind.
    final free = [..._pieces];
    final open = <_Place>[];
    for (final place in places) {
      final i = free.indexWhere(
        (p) => p.fits(place) && p.target.distanceTo(place.position) < 0.01,
      );
      i < 0 ? open.add(place) : free.removeAt(i);
    }
    final isCapture = open.any((place) => !place.onBoard);
    final missing = <_Place>[];
    for (final place in open) {
      final fitting = free.where((p) => p.fits(place)).toList()
        ..sort(
          (a, b) => a.target
              .distanceTo(place.position)
              .compareTo(b.target.distanceTo(place.position)),
        );
      if (fitting.isEmpty) {
        missing.add(place);
      } else {
        free.remove(fitting.first);
        fitting.first.go(place, jump: jump);
      }
    }
    // What is left changed kind: a pawn was promoted, or taken back to a pawn.
    for (final place in missing) {
      final i = free.indexWhere((p) => p.white == place.white);
      final piece = i < 0 ? _Piece(place) : free.removeAt(i);
      if (i < 0) {
        _pieces.add(piece);
        scene.add(piece.node);
      }
      piece
        ..type = place.type
        ..node.mesh = Mesh(_shapes[place.type]!, place.white ? _white : _black)
        ..go(place, jump: jump || i < 0);
    }
    for (final piece in free) {
      scene.remove(piece.node);
      _pieces.remove(piece);
    }

    final night = game.isWhitesMoment ? 0.0 : 1.0;
    if (night != _nightTo) {
      _nightFrom = _night;
      _nightTo = night;
      _nightTime = 0;
    }
    if (jump) {
      _nightTime = 1;
      _paint(night);
    }

    for (final piece in _pieces) {
      if (!open.contains(piece.place)) continue;
      piece.landing = !piece.place.onBoard
          ? TableSound.aside
          : isCapture
          ? TableSound.capture
          : TableSound.landing(piece.type);
    }

    final loser = game.status == GameStatus.checkmate ? game.isWhiteTurn : null;
    for (final piece in _pieces) {
      final falls = piece.type == ChessPieceType.king && piece.white == loser;
      if (falls && !piece.fallen) piece.fallTowards(_roomToFall(game, loser!));
      piece.fallen = falls;
      if (jump) piece.finish();
    }
  }

  /// Where the king of the loser can fall without hitting another piece, as
  /// steps in x and z, or null if it can only lean.
  static (int, int)? _roomToFall(ChessGame game, bool white) {
    for (var i = 0; i < 64; i++) {
      final piece = game.pieceAt((row: i ~/ 8, column: i % 8));
      if (piece?.type != ChessPieceType.king || piece?.isWhite != white) {
        continue;
      }
      final row = i ~/ 8, column = i % 8;
      final forward = white ? -1 : 1;
      for (final (x, z) in [(1, 0), (-1, 0), (0, forward), (0, -forward)]) {
        final next = (row: row + z, column: column + x);
        if (next.row < 0 || next.row > 7) continue;
        if (next.column < 0 || next.column > 7) continue;
        if (game.pieceAt(next) == null) return (x, z);
      }
      // Over the edge, aslant: seen from the front or the back, a king that
      // falls straight would look as if it were standing.
      final aside = column < 4 ? 1 : -1;
      if (row == 0 || row == 7) return (aside, row == 0 ? -1 : 1);
      if (column == 0 || column == 7) return (-aside, forward);
      return null;
    }
    return null;
  }

  void highlight(
    ChessGame game, {
    BoardSquare? selected,
    List<BoardSquare> moves = const [],
  }) {
    final last = game.lastMove;
    for (var i = 0; i < 64; i++) {
      final square = (row: i ~/ 8, column: i % 8);
      final piece = game.pieceAt(square);
      final color = CustomColors.tile(
        isLight: (square.row + square.column).isEven,
        isSelected: square == selected,
        isLastMove: square == last?.from || square == last?.to,
        isCheckedKing:
            game.isCheck &&
            piece?.type == ChessPieceType.king &&
            piece?.isWhite == game.isWhiteTurn,
      );
      _tiles.setInstanceColor(i, color.linear);
    }

    if (selected != _markersFrom || moves.length != _markers.length) {
      _markersFrom = selected;
      _layMarkers(game, moves);
    }

    for (final piece in _pieces) {
      piece.lifted =
          selected != null &&
          piece.target.distanceTo(squareCentre(selected)) < 0.01;
      if (!animate) piece.finish();
    }
  }

  void _layMarkers(ChessGame game, List<BoardSquare> moves) {
    _markers.values.forEach(scene.remove);
    _markers.clear();
    for (final square in moves) {
      final node = Node(
        mesh: Mesh(game.pieceAt(square) == null ? _dot : _ring, _marker),
      )..position = squareCentre(square, height: 0.05);
      _markers[square] = node;
      scene.add(node);
    }
    _markerTime = animate && moves.isNotEmpty ? 0 : 1;
    _growMarkers();
  }

  /// The markers come up one after the other, away from the piece.
  void _growMarkers() {
    final from = _markersFrom;
    if (from == null) return;
    for (final MapEntry(key: square, value: node) in _markers.entries) {
      final distance = squareCentre(square).distanceTo(squareCentre(from));
      final t = ((_markerTime - 0.03 * distance) / 0.2).clamp(0.0, 1.0);
      // A little too large, then back.
      final size = 1 + 2.7 * pow(t - 1, 3) + 1.7 * pow(t - 1, 2);
      node.scale = vm.Vector3.all(max(0.001, size));
    }
  }

  /// The piece shakes its head: it cannot move.
  void refuse(BoardSquare square) {
    if (!animate) return;
    for (final piece in _pieces) {
      if (piece.target.distanceTo(squareCentre(square)) < 0.01) piece.shake();
    }
  }

  /// Everyone on the winner's side jumps for joy, those nearest first.
  void _cheer(_Piece fallen) {
    for (final piece in _pieces) {
      if (piece.white == fallen.white || !piece.place.onBoard) continue;
      piece.hop(after: 0.1 + 0.07 * piece.target.distanceTo(fallen.target));
    }
  }

  void update(double seconds) {
    if (_nightTime < 1) {
      _nightTime = min(1, _nightTime + seconds / 1.1);
      _paint(_nightFrom + (_nightTo - _nightFrom) * _smooth(_nightTime));
    }
    if (_markerTime < 1) {
      _markerTime = min(1, _markerTime + seconds);
      _growMarkers();
    }
    // Pieces that land together are heard as one.
    final sounds = <TableSound>{};
    for (final piece in _pieces) {
      final sound = piece.update(seconds);
      if (sound == null) continue;
      sounds.add(sound);
      if (sound == TableSound.topple) _cheer(piece);
    }
    for (final sound in sounds) {
      onSound?.call(sound);
    }
  }
}

double _smooth(double t) => t * t * (3 - 2 * t);

class _Place {
  final ChessPieceType type;
  final bool white;
  final vm.Vector3 position;
  final double scale;
  final bool onBoard;

  _Place.square(this.type, this.white, BoardSquare square)
    : position = squareCentre(square),
      scale = 1,
      onBoard = true;

  /// Captured pieces stand smaller, in a row in front of who took them.
  _Place.beside(this.type, this.white, int index)
    : position = vm.Vector3(
        (white ? 1 : -1) * (3.9 - index * 0.557),
        -0.62,
        white ? -5.35 : 5.0,
      ),
      scale = 0.74,
      onBoard = false;
}

class _Piece {
  final Node node = Node();
  final bool white;
  ChessPieceType type;

  vm.Vector3 _from, target;
  double _scaleFrom, _scaleTo;
  double _time = 1, _duration = 1;
  double _lift = 0, _fall = 0;

  /// Seconds into a hop, below zero while it waits its turn.
  double? _hop;
  static const _hopTime = 0.42;

  /// What is left of a shake, from 1 to 0.
  double _shake = 0;
  bool lifted = false, fallen = false;

  /// Where it was last sent, and what is heard when it gets there.
  _Place place;
  TableSound? landing;
  vm.Vector3 _fallAxis = vm.Vector3(0, 0, 1);
  double _fallAngle = 0;

  /// Where it is, apart from being lifted or fallen, which are added to it.
  vm.Vector3 _base;

  _Piece(this.place)
    : white = place.white,
      type = place.type,
      _from = place.position,
      target = place.position,
      _base = place.position,
      _scaleFrom = place.scale,
      _scaleTo = place.scale;

  bool fits(_Place place) => type == place.type && white == place.white;

  bool get isMoving =>
      _time < 1 ||
      _hop != null ||
      _shake > 0 ||
      (_lift - (lifted ? 1 : 0)).abs() > 0.001 ||
      (fallen ? _fall < 1 : _fall > 0);

  void go(_Place place, {required bool jump}) {
    this.place = place;
    _from = _base;
    _scaleFrom = node.scale.x;
    target = place.position;
    _scaleTo = place.scale;
    _duration = 0.34 + 0.035 * _from.distanceTo(target);
    _time = 0;
    lifted = false;
    _hop = null;
    _shake = 0;
    if (jump) finish();
  }

  void shake() => _shake = 1;

  void hop({required double after}) => _hop = -after;

  /// Leaves out a hop that has not begun.
  void calmDown() {
    if (_hop case final hop? when hop <= 0) _hop = null;
  }

  void fallTowards((int, int)? step) {
    final (x, z) = step ?? (white ? 1 : -1, 0);
    _fallAxis = vm.Vector3(z.toDouble(), 0, -x.toDouble())..normalize();
    _fallAngle = step == null ? 0.34 : pi / 2 - 0.09;
  }

  void finish() {
    landing = null;
    _hop = null;
    _shake = 0;
    _time = 1;
    _lift = lifted ? 1 : 0;
    _fall = fallen ? 1 : 0;
    _place();
  }

  /// Moves on, and returns what is heard at this moment, if anything.
  TableSound? update(double seconds) {
    if (!isMoving) return null;
    TableSound? sound;
    _time = min(1, _time + seconds / _duration);
    if (_hop case final hop?) {
      _hop = hop + seconds < _hopTime ? hop + seconds : null;
    }
    _shake = max(0, _shake - seconds / 0.4);
    // A little early: the piece is all but down, and sound takes a moment.
    if (landing != null && (1 - _time) * _duration < 0.03) {
      sound = landing;
      landing = null;
    }
    // Lifting is quick and eases out. A king falls only once all is still.
    _lift += ((lifted ? 1 : 0) - _lift) * (1 - exp(-seconds * 16));
    if (!fallen) {
      _fall = max(0, _fall - seconds * 4);
    } else if (_time == 1 && _fall < 1) {
      _fall = min(1, _fall + seconds * (0.25 + _fall * 3.2));
      if (_fall == 1) sound = TableSound.topple;
    }
    _place();
    return sound;
  }

  void _place() {
    final t = _smooth(_time);
    final arc = sin(pi * t) * min(1.5, 0.35 + 0.16 * _from.distanceTo(target));
    final at = _from + (target - _from) * t;
    at.y += _time < 1 ? arc : 0;
    if (_hop case final hop? when hop > 0) {
      at.y += 0.42 * sin(pi * hop / _hopTime);
    }
    _base = at.clone();
    at.y += 0.28 * _lift;
    at.x += 0.09 * _shake * sin(_shake * 6 * pi);

    // A fallen king rests on the rim of its base and the side of its crown.
    final angle = _fall * _fallAngle;
    at.y += sin(angle) * 0.36 * _scaleTo;
    // Knights turn aside, to show the player their profile.
    final facing =
        (white ? 0.0 : pi) + (type == ChessPieceType.knight ? 0.95 : 0.0);
    node
      ..position = at
      ..rotation =
          vm.Quaternion.axisAngle(_fallAxis, angle) *
          vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), facing)
      ..scale = vm.Vector3.all(_scaleFrom + (_scaleTo - _scaleFrom) * t);
  }
}
