import 'dart:math';

import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/scene/table_camera.dart';
import 'package:chess/scene/table_scene.dart';
import 'package:chess/sound/table_sounds.dart';
import 'package:chess/ui/widgets/fading.dart';
import 'package:chess/ui/widgets/flat_board.dart';
import 'package:chess/ui/widgets/painted_landscape.dart';
import 'package:chess/ui/widgets/square.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' hide Material;
import 'package:material_ui/material_ui.dart';

/// The table, filling its parent, with the board kept clear of [insets].
///
/// The board is flat if the players want it so, or if the device cannot draw
/// the 3D scene.
class BoardView extends StatefulWidget {
  final ChessGame game;
  final BoardSquare? selected;
  final List<BoardSquare> moves;

  /// Whose chair the board is seen from.
  final bool fromWhite;
  final bool isFlat;
  final bool hasSounds;

  /// Whether the main menu is shown. The camera then looks across the board
  /// at the country behind it, and the flat board waits out of sight.
  final bool isInMenu;
  final EdgeInsets insets, menuInsets;
  final ValueChanged<BoardSquare> onSquareTapped;

  /// Called if the device cannot draw the 3D scene.
  final VoidCallback on3DUnavailable;

  /// Makes the scene. Tests replace it, as they have no Flutter GPU.
  @visibleForTesting
  static Future<TableScene> Function() loadScene = TableScene.load;

  /// Makes the sounds. Tests replace it, to listen.
  @visibleForTesting
  static TableSounds Function() createSounds = TableSounds.new;

  const BoardView({
    super.key,
    required this.game,
    required this.selected,
    required this.moves,
    required this.fromWhite,
    required this.isFlat,
    required this.hasSounds,
    required this.isInMenu,
    required this.insets,
    required this.menuInsets,
    required this.onSquareTapped,
    required this.on3DUnavailable,
  });

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  final _view = SceneViewController();
  final _camera = TableCamera(pitch: TableCamera.menu);
  final _sounds = BoardView.createSounds();
  TableScene? _table;
  bool _failed = false;

  /// How far the camera has come from the main menu, 0, to a chair, 1.
  double _risen = 0;

  /// Whose chair it is in or on its way to, from 0 for White to 1 for Black.
  late double _turn = _turnGoal;

  /// Seconds spent in the main menu, where the camera drifts to a halt.
  double _menuTime = 0;

  /// Whether the scene has begun to draw, which can be long after it loaded,
  /// and whether it has then faded in over the painted country.
  bool _drawn = false, _covered = false;

  /// Seconds since the last move, so the board turns only once it has landed.
  double _sinceMove = 10;
  bool _landed = true;

  double get _turnGoal => widget.fromWhite ? 0 : 1;
  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _shown = widget.game.moves.length;
    _shownBoard = _boardOf(widget.game);
    _sounds.load();
    _load();
  }

  @override
  void dispose() {
    _table?.onSound = null;
    _sounds.dispose();
    super.dispose();
  }

  void _play(TableSound sound) {
    if (sound == TableSound.topple) {
      HapticFeedback.heavyImpact();
    } else if (sound != TableSound.aside) {
      HapticFeedback.lightImpact();
    }
    if (widget.hasSounds) _sounds.play(sound);
  }

  /// What is heard when the pieces on the flat board arrive.
  TableSound? _pending;

  void _playPending() {
    final sound = _pending;
    _pending = null;
    if (sound != null) _play(sound);
  }

  bool get _showsFlat => _failed || widget.isFlat;

  /// The sound of a change that the 3D scene does not animate, or null if no
  /// piece went anywhere.
  TableSound? _soundOfChange(List<ChessPiece?> before, List<ChessPiece?> now) {
    final arrived = [
      for (final (i, piece) in now.indexed)
        if (piece != null &&
            (piece.type != before[i]?.type ||
                piece.isWhite != before[i]?.isWhite))
          TableSound.landing(piece.type),
    ];
    if (arrived.isEmpty) return null;
    int count(List<ChessPiece?> board) => board.nonNulls.length;
    if (count(now) < count(before)) return TableSound.capture;
    // The heaviest drowns out the others.
    return arrived.reduce((a, b) => a.index > b.index ? a : b);
  }

  static List<ChessPiece?> _boardOf(ChessGame game) => [
    for (var i = 0; i < 64; i++) game.pieceAt((row: i ~/ 8, column: i % 8)),
  ];

  Future<void> _load() async {
    try {
      final table = await BoardView.loadScene();
      if (!mounted) return;
      table
        ..onSound = _play
        ..show(widget.game, immediately: true);
      setState(() => _table = table);
      _highlight();
    } catch (error, stack) {
      debugPrint('Drawing the board flat, as 3D is unavailable: $error');
      debugPrintStack(stackTrace: stack, maxFrames: 5);
      if (!mounted) return;
      setState(() => _failed = true);
      widget.on3DUnavailable();
    }
  }

  void _highlight() => _table?.highlight(
    widget.game,
    selected: widget.selected,
    moves: widget.moves,
  );

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    _table?.animate = !_reduceMotion;
    if (!identical(old.game, widget.game) ||
        _shown != widget.game.moves.length) {
      _table?.show(widget.game, immediately: widget.isFlat);
      final board = _boardOf(widget.game);
      if (_table == null || _showsFlat || _reduceMotion) {
        // The pieces may still have been on their way.
        _playPending();
        _pending = _soundOfChange(_shownBoard, board);
        if (!_showsFlat) {
          final isMate = widget.game.status == GameStatus.checkmate;
          if (isMate && _pending != null) _pending = TableSound.topple;
          _playPending();
        }
      }
      _shownBoard = board;
      _sinceMove = 0;
      _landed = widget.isFlat;
    } else if (widget.isFlat && !old.isFlat) {
      // Or what was still moving would go on, and be heard, when 3D is back.
      _table?.show(widget.game, immediately: true);
      _landed = true;
    }
    _shown = widget.game.moves.length;
    if (widget.isFlat) {
      _turn = _turnGoal;
      _risen = _riseGoal;
      _drawn = _covered = false;
    }
    // The camera is still too low to go round, so it would only swerve.
    if (_risen < 0.35) {
      _turn = _turnGoal;
      _turnSpeed = 0;
    }
    if (!_showsFlat) _pending = null;
    _highlight();
    final selected = widget.selected;
    if (selected != null && selected != old.selected && widget.moves.isEmpty) {
      _table?.refuse(selected);
    }
    _view.requestFrame(settleFrames: 3);
  }

  /// What was shown last. The game itself changes as moves are played, so it
  /// cannot be compared with the one before.
  late int _shown;
  late List<ChessPiece?> _shownBoard;

  void _tick(Duration elapsed, double seconds) {
    final table = _table!;
    if (!_drawn) setState(() => _drawn = true);
    // A frame after a pause must not skip the whole animation.
    final step = min(seconds, 1 / 20);
    table.update(step);
    _sinceMove += step;

    if (!_landed && !table.piecesMoving) {
      _landed = true;
    }

    final turning = (_turnGoal - _turn).abs() > 0.0005;
    final drifting = widget.isInMenu && _menuTime < _driftTime;
    if (_reduceMotion) {
      _turn = _turnGoal;
      _risen = _riseGoal;
      _menuTime = _driftTime;
    } else {
      if (turning && _landed && _sinceMove > 0.55) {
        _turn = _approach(_turn, _turnGoal, step, _turnSpeed);
        _turnSpeed = min(1, _turnSpeed + step * 2.2);
      } else if (!turning) {
        _turnSpeed = 0;
      }
      // It needs longer if it also has to go round to Black.
      final way = step / (_turn > 0.5 ? 2.8 : 1.9);
      _risen += (_riseGoal - _risen).clamp(-way, way);
      if (drifting) _menuTime += step;
    }
    _placeCamera();
    if (table.isMoving || turning || drifting || _risen != _riseGoal) {
      _view.requestFrame(settleFrames: 3);
    }
  }

  double get _riseGoal => widget.isInMenu ? 0 : 1;
  static const _driftTime = 45.0;

  void _placeCamera() {
    final t = Curves.easeInOutCubic.transform(_risen);
    // Always more slowly, so nobody sees it stop.
    final drift = pow(1 - min(1, _menuTime / _driftTime), 3);
    // The menu is seen from White's side. For Black, the camera goes round
    // only once it is above the hills.
    final aloft = Curves.easeInOut.transform(
      ((_risen - 0.4) / 0.6).clamp(0.0, 1.0),
    );
    _camera
      ..pitch = TableCamera.menu + (TableCamera.chair - TableCamera.menu) * t
      ..turn = _turn * aloft + (1 - t) * (0.03 - 0.11 * drift)
      ..insets = EdgeInsets.lerp(widget.menuInsets, widget.insets, t)!;
    _table!
      ..risen = t
      ..cameraDistance = _camera.camera.position.length;
    // Later it looks down, away from the sky.
    if (t < 0.3) {
      final room = widget.menuInsets.deflateRect(Offset.zero & _camera.size);
      _table!.aimSky(
        _camera.rayThrough(Offset(room.left + room.width * 0.74, 0)),
      );
    }
  }

  double _turnSpeed = 0;

  static double _approach(double from, double to, double step, double speed) {
    final next = from + (to - from) * (1 - exp(-step * 5.5 * speed));
    return (to - next).abs() < 0.0005 ? to : next;
  }

  void _tapped(TapUpDetails details) {
    // Still on its way: this may be the second tap of a double tap.
    if (_risen < 0.9) return;
    final square = TableScene.squareAt(
      _camera.rayThrough(details.localPosition),
      widget.game,
      widget.moves,
    );
    if (square != null) widget.onSquareTapped(square);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final table = _table;
        final country = PaintedLandscape(isDay: widget.game.isWhitesMoment);
        if (_showsFlat) {
          return Stack(
            fit: StackFit.expand,
            children: [
              country,
              Fading(
                isShown: !widget.isInMenu,
                keepsChild: true,
                child: _buildFlat(size),
              ),
            ],
          );
        }
        if (table == null) return country;

        final insets = widget.insets;
        _camera.size = size;
        _placeCamera();

        // Where the squares are once the camera has come to rest.
        final resting = TableCamera(
          pitch: TableCamera.chair,
          size: size,
          insets: insets,
        )..turn = _turnGoal;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (!_covered) country,
            AnimatedOpacity(
              // Or the scene would start again as the picture is removed.
              key: const ValueKey('scene'),
              opacity: _drawn ? 1 : 0,
              duration: Duration(milliseconds: _reduceMotion ? 1 : 700),
              onEnd: () => setState(() => _covered = _drawn),
              child: SceneView(
                table.scene,
                cameraBuilder: (_) => _camera.camera,
                controller: _view,
                renderMode: SceneRenderMode.onDemand,
                settleFrames: 3,
                onTick: _tick,
                warmUp: true,
              ),
            ),
            if (!widget.isInMenu)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: _tapped,
                child: Stack(
                  children: [
                    for (final (square, rect) in resting.squareRects())
                      Positioned.fromRect(
                        rect: rect,
                        child: _buildSquare(square, isFlat: false),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildFlat(Size size) => FlatBoard(
    game: widget.game,
    selected: widget.selected,
    fromWhite: widget.fromWhite,
    room: widget.insets.deflateRect(Offset.zero & size),
    buildSquare: (square) => _buildSquare(square, isFlat: true),
    onLanded: _playPending,
    onFallen: () => _play(TableSound.topple),
  );

  Widget _buildSquare(BoardSquare square, {required bool isFlat}) {
    final game = widget.game;
    final piece = game.pieceAt(square);
    return Square(
      key: ValueKey(square),
      name: square.name,
      isLight: (square.row + square.column).isEven,
      piece: piece,
      isSelected: square == widget.selected,
      isValidMove: widget.moves.contains(square),
      isLastMove: square == game.lastMove?.from || square == game.lastMove?.to,
      isCheckedKing:
          game.isCheck &&
          piece?.type == ChessPieceType.king &&
          piece?.isWhite == game.isWhiteTurn,
      isFlat: isFlat,
      onTap: () => widget.onSquareTapped(square),
    );
  }
}
