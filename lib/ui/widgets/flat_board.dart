import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/game/piece.dart';
import 'package:chess/ui/widgets/piece_icon.dart';
import 'package:material_ui/material_ui.dart';

/// The board seen from straight above, with the usual symbols for the pieces.
///
/// Like the 3D scene, it compares each position with where the pieces stand
/// and moves them there. Then a beaten king falls, and the board turns.
class FlatBoard extends StatefulWidget {
  final ChessGame game;
  final BoardSquare? selected;
  final bool fromWhite;

  /// The space for the board and the captured pieces.
  final Rect room;

  /// Draws the square under a piece.
  final Widget Function(BoardSquare square) buildSquare;

  /// Called when the pieces have arrived, and when a beaten king has fallen.
  final VoidCallback onLanded, onFallen;

  const FlatBoard({
    super.key,
    required this.game,
    required this.selected,
    required this.fromWhite,
    required this.room,
    required this.buildSquare,
    required this.onLanded,
    required this.onFallen,
  });

  @override
  State<FlatBoard> createState() => _FlatBoardState();
}

class _FlatBoardState extends State<FlatBoard>
    with SingleTickerProviderStateMixin {
  static const _landed = 0.32, _fallen = 0.62;
  static const _slide = Interval(0, _landed, curve: Curves.easeInOutCubic);
  static const _fall = Interval(_landed, _fallen, curve: Curves.easeInQuad);
  static const _turn = Interval(
    _landed + 0.06,
    1,
    curve: Curves.easeInOutCubic,
  );

  late final _change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  )..addListener(_report);

  final _pieces = <_FlatPiece>[];
  late int _shown;
  bool _reportLanding = false, _reportFall = false;

  /// How far the board is turned, from 0 for White to 1 for Black.
  late double _turnFrom, _turnTo;

  double get _turned =>
      _turnFrom + (_turnTo - _turnFrom) * _turn.transform(_change.value);

  @override
  void initState() {
    super.initState();
    _turnFrom = _turnTo = widget.fromWhite ? 0 : 1;
    _place();
  }

  @override
  void dispose() {
    _change.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(FlatBoard old) {
    super.didUpdateWidget(old);
    final turn = widget.fromWhite ? 0.0 : 1.0;
    final hasMoved =
        !identical(old.game, widget.game) || _shown != widget.game.moves.length;
    if (!hasMoved && turn == _turnTo) return;

    // Everything goes on from where it is, even in the middle of a change.
    final turned = _turned;
    for (final piece in _pieces) {
      piece
        ..from = piece.at(_slide.transform(_change.value))
        ..tiltFrom = piece.tilt(_fall.transform(_change.value));
    }
    if (_change.value >= _landed) {
      _pieces.removeWhere((piece) => piece.isTaken);
    }
    _turnFrom = turned;
    _turnTo = turn;
    if (hasMoved) {
      _place();
      _reportLanding = true;
      _reportFall = widget.game.status == GameStatus.checkmate;
    }
    MediaQuery.disableAnimationsOf(context)
        ? _change.value = 1
        : _change.forward(from: 0);
  }

  void _report() {
    if (_reportLanding && _change.value >= _landed) {
      _reportLanding = false;
      widget.onLanded();
    }
    if (_reportFall && _change.value >= _fallen) {
      _reportFall = false;
      widget.onFallen();
    }
  }

  /// Sends every piece to its square. One that is already there stays; the
  /// others go to the nearest square that needs a piece of their kind.
  void _place() {
    final game = widget.game;
    _shown = game.moves.length;
    final loser = game.status == GameStatus.checkmate ? game.isWhiteTurn : null;
    final free = _pieces.where((piece) => !piece.isTaken).toList();
    _pieces.removeWhere((piece) => piece.isTaken);

    final open = <(ChessPiece, Offset)>[];
    for (var i = 0; i < 64; i++) {
      final piece = game.pieceAt((row: i ~/ 8, column: i % 8));
      if (piece == null) continue;
      final spot = Offset(i % 8 - 3.5, i ~/ 8 - 3.5);
      final there = free.indexWhere(
        (p) => p.to == spot && p.type == piece.type && p.white == piece.isWhite,
      );
      there < 0 ? open.add((piece, spot)) : free.removeAt(there);
    }
    final missing = <(ChessPiece, Offset)>[];
    for (final (piece, spot) in open) {
      final nearest = _nearest(
        free.where((p) => p.type == piece.type && p.white == piece.isWhite),
        spot,
      );
      if (nearest == null) {
        missing.add((piece, spot));
      } else {
        free.remove(nearest);
        nearest.to = spot;
        // On top of the pieces it passes.
        _pieces
          ..remove(nearest)
          ..add(nearest);
      }
    }
    for (final (piece, spot) in missing) {
      // A pawn that was promoted, or a queen that is a pawn again; or else a
      // captured piece that is back.
      final pawn = _nearest(free.where((p) => p.white == piece.isWhite), spot);
      free.remove(pawn);
      _pieces
        ..remove(pawn)
        ..add(
          _FlatPiece(piece.type, piece.isWhite, spot)
            ..from = pawn?.from ?? spot,
        );
    }
    for (final piece in free) {
      piece.isTaken = true;
    }
    for (final piece in _pieces) {
      piece.tiltTo = piece.type == ChessPieceType.king && piece.white == loser
          ? 1
          : 0;
      piece.tiltFrom ??= piece.tiltTo;
    }
  }

  static _FlatPiece? _nearest(Iterable<_FlatPiece> pieces, Offset spot) {
    _FlatPiece? nearest;
    for (final piece in pieces) {
      if (nearest == null ||
          (piece.to - spot).distance < (nearest.to - spot).distance) {
        nearest = piece;
      }
    }
    return nearest;
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    // A row of captured pieces fits above and below the board.
    final side = max(0.0, min(room.width, room.height / 1.22));
    final cell = side / 8;
    final board = Rect.fromCenter(
      center: room.center,
      width: side,
      height: side,
    );
    final squares = Stack(
      children: [
        for (var row = 0; row < 8; row++)
          for (var column = 0; column < 8; column++)
            Positioned(
              left: column * cell,
              top: row * cell,
              width: cell,
              height: cell,
              child: widget.buildSquare((row: row, column: column)),
            ),
      ],
    );

    return AnimatedBuilder(
      animation: _change,
      child: squares,
      builder: (context, squares) {
        final angle = _turned * pi;
        // Smaller while it is aslant, so that the corners stay in view.
        final zoom = 1 / (cos(angle).abs() + sin(angle).abs());
        final slide = _slide.transform(_change.value);
        final fall = _fall.transform(_change.value);
        final selected = widget.selected;
        return Stack(
          children: [
            Positioned.fromRect(
              rect: board,
              child: Transform.scale(
                scale: zoom,
                child: Transform.rotate(
                  angle: angle,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        left: -5,
                        top: -5,
                        right: -5,
                        bottom: -5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: CustomColors.board,
                            borderRadius: BorderRadius.circular(cell * 0.2),
                          ),
                        ),
                      ),
                      squares!,
                    ],
                  ),
                ),
              ),
            ),
            // Each player's captures lie on their own side.
            for (final white in const [true, false])
              _buildCaptured(
                board,
                white: white,
                isAbove: white == (_turned < 0.5),
                opacity: cos(angle).abs(),
              ),
            for (final piece in _pieces)
              if (!piece.isTaken || slide < 1)
                Positioned.fromRect(
                  key: ObjectKey(piece),
                  rect: Rect.fromCenter(
                    center:
                        board.center +
                        _rotated(piece.at(slide), angle) * cell * zoom,
                    width: cell * 0.74 * zoom,
                    height: cell * 0.74 * zoom,
                  ),
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: piece.isTaken ? 1 - slide : 1,
                      child: Transform.rotate(
                        angle: piece.tilt(fall) * 1.45,
                        child: AnimatedScale(
                          scale:
                              selected != null &&
                                  piece.to ==
                                      Offset(
                                        selected.column - 3.5,
                                        selected.row - 3.5,
                                      )
                              ? 1.16
                              : 1,
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutBack,
                          child: PieceIcon(
                            piece: ChessPiece(
                              type: piece.type,
                              isWhite: piece.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  static Offset _rotated(Offset p, double angle) => Offset(
    p.dx * cos(angle) - p.dy * sin(angle),
    p.dx * sin(angle) + p.dy * cos(angle),
  );

  Widget _buildCaptured(
    Rect board, {
    required bool white,
    required bool isAbove,
    required double opacity,
  }) {
    final pieces = widget.game.capturedPieces(white: white).toList();
    final size = board.width / 17;
    return Positioned(
      left: board.left,
      top: isAbove ? board.top - size * 1.5 : board.bottom + size * 0.4,
      height: size * 1.1,
      child: Opacity(
        opacity: opacity,
        // Both colours stand out on a tile, but not on the country.
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: CustomColors.flatDarkTile,
            borderRadius: BorderRadius.circular(size * 0.55),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: pieces.isEmpty ? 0 : size * 0.3,
            ),
            child: Row(
              children: [
                for (final piece in pieces)
                  SizedBox.square(
                    dimension: size,
                    child: PieceIcon(piece: piece),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FlatPiece {
  final ChessPieceType type;
  final bool white;

  /// Places are in squares from the middle of the board, as White sees it.
  Offset from, to;
  double? tiltFrom;
  double tiltTo = 0;

  /// Captured, and fading away under the piece that took it.
  bool isTaken = false;

  _FlatPiece(this.type, this.white, this.to) : from = to;

  Offset at(double t) => Offset.lerp(from, to, t)!;
  double tilt(double t) => tiltFrom! + (tiltTo - tiltFrom!) * t;
}
