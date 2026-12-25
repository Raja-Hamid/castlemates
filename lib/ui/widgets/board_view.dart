import 'dart:math';

import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/scene/table_camera.dart';
import 'package:chess/scene/table_scene.dart';
import 'package:chess/ui/widgets/piece_icon.dart';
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
  final EdgeInsets insets;
  final ValueChanged<BoardSquare> onSquareTapped;

  /// Makes the scene. Tests replace it, as they have no Flutter GPU.
  @visibleForTesting
  static Future<TableScene> Function() loadScene = TableScene.load;

  const BoardView({
    super.key,
    required this.game,
    required this.selected,
    required this.moves,
    required this.fromWhite,
    required this.isFlat,
    required this.insets,
    required this.onSquareTapped,
  });

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  static const _entrance = 0.42;

  final _view = SceneViewController();
  final _camera = TableCamera(pitch: _entrance);
  TableScene? _table;
  bool _failed = false;

  /// Seconds since the last move, so the board turns only once it has landed.
  double _sinceMove = 10;
  bool _landed = true;

  double get _turnGoal => widget.fromWhite ? 0 : 1;
  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _camera.turn = _turnGoal;
    _load();
  }

  Future<void> _load() async {
    try {
      final table = await BoardView.loadScene();
      if (!mounted) return;
      table.show(widget.game, immediately: true);
      setState(() => _table = table);
      _highlight();
    } catch (error, stack) {
      debugPrint('Drawing the board flat, as 3D is unavailable: $error');
      debugPrintStack(stackTrace: stack, maxFrames: 5);
      if (mounted) setState(() => _failed = true);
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
      _sinceMove = 0;
      _landed = false;
    }
    _shown = widget.game.moves.length;
    if (widget.isFlat) _camera.turn = _turnGoal;
    _highlight();
    _view.requestFrame(settleFrames: 3);
  }

  late int _shown = widget.game.moves.length;

  void _tick(Duration elapsed, double seconds) {
    final table = _table!;
    // A frame after a pause must not skip the whole animation.
    final step = min(seconds, 1 / 20);
    table.update(step);
    _sinceMove += step;

    if (!_landed && !table.piecesMoving) {
      _landed = true;
      HapticFeedback.lightImpact();
    }

    final turning = (_turnGoal - _camera.turn).abs() > 0.0005;
    final tilting = (TableCamera.chair - _camera.pitch).abs() > 0.0005;
    if (_reduceMotion) {
      _camera
        ..turn = _turnGoal
        ..pitch = TableCamera.chair;
    } else {
      if (turning && _landed && _sinceMove > 0.55) {
        _camera.turn = _approach(_camera.turn, _turnGoal, step, _turnSpeed);
        _turnSpeed = min(1, _turnSpeed + step * 2.2);
      } else if (!turning) {
        _turnSpeed = 0;
      }
      _camera.pitch = _approach(_camera.pitch, TableCamera.chair, step, 0.7);
    }
    if (table.isMoving || turning || tilting) {
      _view.requestFrame(settleFrames: 3);
    }
  }

  double _turnSpeed = 0;

  static double _approach(double from, double to, double step, double speed) {
    final next = from + (to - from) * (1 - exp(-step * 5.5 * speed));
    return (to - next).abs() < 0.0005 ? to : next;
  }

  void _tapped(TapUpDetails details) {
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
        if (_failed || widget.isFlat) return _buildFlat(size);

        final insets = widget.insets;
        _camera
          ..size = size
          ..insets = insets;
        final table = _table;
        if (table == null) return const SizedBox.expand();

        // Where the squares are once the camera has come to rest.
        final resting = TableCamera(
          pitch: TableCamera.chair,
          size: size,
          insets: insets,
        )..turn = _turnGoal;
        return Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder(
              tween: Tween(begin: _reduceMotion ? 1.0 : 0.0, end: 1.0),
              duration: const Duration(milliseconds: 500),
              builder: (_, opacity, scene) =>
                  Opacity(opacity: opacity, child: scene),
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

  Widget _buildFlat(Size size) {
    final room = widget.insets.deflateRect(Offset.zero & size);
    // A row of captured pieces fits above and below the board.
    final side = max(0.0, min(room.width, room.height / 1.22));
    final cell = side / 8, tray = side * 0.11;
    final board = Rect.fromCenter(
      center: room.center,
      width: side,
      height: side,
    );
    Widget captured({required bool white, required double top}) => Positioned(
      left: board.left,
      top: top,
      width: side,
      height: tray,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            for (final piece in widget.game.capturedPieces(white: white))
              SizedBox.square(
                dimension: side / 16,
                child: PieceIcon(piece: piece),
              ),
          ],
        ),
      ),
    );

    return Stack(
      children: [
        // Each player's captures lie on their own side.
        captured(white: widget.fromWhite, top: board.top - tray),
        captured(white: !widget.fromWhite, top: board.bottom),
        for (var row = 0; row < 8; row++)
          for (var column = 0; column < 8; column++)
            Positioned.fromRect(
              rect:
                  board.topLeft +
                      Offset(
                        (widget.fromWhite ? column : 7 - column) * cell,
                        (widget.fromWhite ? row : 7 - row) * cell,
                      ) &
                  Size.square(cell),
              child: _buildSquare((row: row, column: column), isFlat: true),
            ),
      ],
    );
  }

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
