import 'package:chess/game/piece.dart';

/// A square on the board. Row 0 is Black's back rank, row 7 is White's.
typedef BoardSquare = ({int row, int column});

enum GameStatus { playing, checkmate }

/// The rules and state of one game, independent of any UI.
class ChessGame {
  static const String _startPosition =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w';

  static const _straightSteps = [(-1, 0), (1, 0), (0, -1), (0, 1)];
  static const _diagonalSteps = [(-1, -1), (-1, 1), (1, -1), (1, 1)];
  static const _allSteps = [..._straightSteps, ..._diagonalSteps];
  static const _knightJumps = [
    (-2, -1),
    (-2, 1),
    (-1, -2),
    (-1, 2),
    (1, -2),
    (1, 2),
    (2, -1),
    (2, 1),
  ];

  static const _pieceLetters = {
    'p': ChessPieceType.pawn,
    'n': ChessPieceType.knight,
    'b': ChessPieceType.bishop,
    'r': ChessPieceType.rook,
    'q': ChessPieceType.queen,
    'k': ChessPieceType.king,
  };

  final List<List<ChessPiece?>> _board;
  final List<ChessPiece> _captured;
  bool _whiteTurn;
  bool _hasStarted;
  late bool _isCheck;
  late GameStatus _status;

  /// A new game from the standard starting position.
  ChessGame() : this.fromFen(_startPosition);

  /// Reads the piece placement and side to move of a FEN string. The other
  /// FEN fields are ignored, as the rules they describe are not implemented.
  ChessGame.fromFen(String fen)
      : _board = _parsePlacement(fen.split(' ').first),
        _captured = [],
        _whiteTurn = _parseWhiteTurn(fen),
        _hasStarted = false {
    _updateStatus();
  }

  /// An independent copy of [other].
  ChessGame.copy(ChessGame other)
      : _board = [
          for (final row in other._board) [...row]
        ],
        _captured = [...other._captured],
        _whiteTurn = other._whiteTurn,
        _hasStarted = other._hasStarted,
        _isCheck = other._isCheck,
        _status = other._status;

  bool get isWhiteTurn => _whiteTurn;

  /// Whether any move has been played.
  bool get hasStarted => _hasStarted;

  /// Whether the side to move is in check (also true at checkmate).
  bool get isCheck => _isCheck;

  GameStatus get status => _status;

  bool get isOver => _status != GameStatus.playing;

  /// The captured pieces of one side, in the order they were taken.
  List<ChessPiece> capturedPieces({required bool white}) =>
      [..._captured.where((piece) => piece.isWhite == white)];

  ChessPiece? pieceAt(BoardSquare square) => _board[square.row][square.column];

  /// The squares the piece on [from] may move to. Empty if the square is
  /// empty or holds a piece of the side that is not to move.
  List<BoardSquare> legalMovesFrom(BoardSquare from) {
    final piece = pieceAt(from);
    if (piece == null || piece.isWhite != _whiteTurn) return [];
    return [
      for (final to in _candidateMoves(from, piece))
        if (_keepsKingSafe(from, to)) to
    ];
  }

  /// Plays a move and passes the turn. Returns false, changing nothing, if
  /// the move is not legal.
  bool move(BoardSquare from, BoardSquare to) {
    if (!legalMovesFrom(from).contains(to)) return false;

    final captured = _movePiece(from, to);
    if (captured != null) _captured.add(captured);
    _whiteTurn = !_whiteTurn;
    _hasStarted = true;
    _updateStatus();
    return true;
  }

  void _updateStatus() {
    _isCheck = _isKingAttacked(white: _whiteTurn);
    _status = _isCheck && !_hasLegalMove()
        ? GameStatus.checkmate
        : GameStatus.playing;
  }

  bool _hasLegalMove() =>
      _allSquares.any((square) => legalMovesFrom(square).isNotEmpty);

  /// Moves a piece without any checks and returns what it captured.
  ChessPiece? _movePiece(BoardSquare from, BoardSquare to) {
    final captured = pieceAt(to);
    _put(to, pieceAt(from));
    _put(from, null);
    return captured;
  }

  /// Tries a move on the board, then takes it back.
  bool _keepsKingSafe(BoardSquare from, BoardSquare to) {
    final piece = pieceAt(from)!;
    final captured = _movePiece(from, to);
    final isSafe = !_isKingAttacked(white: piece.isWhite);
    _put(from, piece);
    _put(to, captured);
    return isSafe;
  }

  /// How [piece] can move from [from], ignoring whether its king is left in
  /// check.
  List<BoardSquare> _candidateMoves(BoardSquare from, ChessPiece piece) =>
      switch (piece.type) {
        ChessPieceType.pawn => _pawnMoves(from, piece),
        ChessPieceType.knight => _stepMoves(from, piece, _knightJumps),
        ChessPieceType.king => _stepMoves(from, piece, _allSteps),
        ChessPieceType.rook => _slideMoves(from, piece, _straightSteps),
        ChessPieceType.bishop => _slideMoves(from, piece, _diagonalSteps),
        ChessPieceType.queen => _slideMoves(from, piece, _allSteps),
      };

  List<BoardSquare> _pawnMoves(BoardSquare from, ChessPiece pawn) {
    final forward = _forward(white: pawn.isWhite);
    final startRow = pawn.isWhite ? 6 : 1;
    final moves = <BoardSquare>[];

    final oneAhead = _offset(from, forward, 0);
    if (oneAhead != null && pieceAt(oneAhead) == null) {
      moves.add(oneAhead);
      if (from.row == startRow) {
        final twoAhead = _offset(from, 2 * forward, 0)!;
        if (pieceAt(twoAhead) == null) moves.add(twoAhead);
      }
    }

    for (final side in const [-1, 1]) {
      final diagonal = _offset(from, forward, side);
      final target = diagonal == null ? null : pieceAt(diagonal);
      if (target != null && target.isWhite != pawn.isWhite) {
        moves.add(diagonal!);
      }
    }
    return moves;
  }

  List<BoardSquare> _stepMoves(
      BoardSquare from, ChessPiece piece, List<(int, int)> steps) {
    final moves = <BoardSquare>[];
    for (final (rows, columns) in steps) {
      final to = _offset(from, rows, columns);
      if (to != null && pieceAt(to)?.isWhite != piece.isWhite) moves.add(to);
    }
    return moves;
  }

  List<BoardSquare> _slideMoves(
      BoardSquare from, ChessPiece piece, List<(int, int)> directions) {
    final moves = <BoardSquare>[];
    for (final (rows, columns) in directions) {
      var to = _offset(from, rows, columns);
      while (to != null) {
        final blocker = pieceAt(to);
        if (blocker?.isWhite != piece.isWhite) moves.add(to);
        if (blocker != null) break;
        to = _offset(to, rows, columns);
      }
    }
    return moves;
  }

  bool _isKingAttacked({required bool white}) {
    final king = _allSquares.firstWhere((square) {
      final piece = pieceAt(square);
      return piece?.type == ChessPieceType.king && piece?.isWhite == white;
    });
    return _isAttacked(king, byWhite: !white);
  }

  /// Whether a side attacks [target], whatever stands on it. Looks outward
  /// from the target for a piece that could reach it.
  bool _isAttacked(BoardSquare target, {required bool byWhite}) {
    bool isAttacker(BoardSquare? square, ChessPieceType type) {
      final piece = square == null ? null : pieceAt(square);
      return piece?.type == type && piece?.isWhite == byWhite;
    }

    bool isSteppedOn(List<(int, int)> steps, ChessPieceType type) => steps
        .any((step) => isAttacker(_offset(target, step.$1, step.$2), type));

    bool isSlidOnto(List<(int, int)> directions, ChessPieceType type) {
      for (final (rows, columns) in directions) {
        var square = _offset(target, rows, columns);
        while (square != null && pieceAt(square) == null) {
          square = _offset(square, rows, columns);
        }
        if (isAttacker(square, type) ||
            isAttacker(square, ChessPieceType.queen)) {
          return true;
        }
      }
      return false;
    }

    final backward = -_forward(white: byWhite);
    return isSteppedOn([(backward, -1), (backward, 1)], ChessPieceType.pawn) ||
        isSteppedOn(_knightJumps, ChessPieceType.knight) ||
        isSteppedOn(_allSteps, ChessPieceType.king) ||
        isSlidOnto(_straightSteps, ChessPieceType.rook) ||
        isSlidOnto(_diagonalSteps, ChessPieceType.bishop);
  }

  void _put(BoardSquare square, ChessPiece? piece) =>
      _board[square.row][square.column] = piece;

  static int _forward({required bool white}) => white ? -1 : 1;

  /// The square a number of rows and columns away, or null if off the board.
  static BoardSquare? _offset(BoardSquare from, int rows, int columns) {
    final row = from.row + rows;
    final column = from.column + columns;
    final isOnBoard = row >= 0 && row < 8 && column >= 0 && column < 8;
    return isOnBoard ? (row: row, column: column) : null;
  }

  static final List<BoardSquare> _allSquares = [
    for (var row = 0; row < 8; row++)
      for (var column = 0; column < 8; column++) (row: row, column: column)
  ];

  static bool _parseWhiteTurn(String fen) {
    final fields = fen.split(' ');
    return switch (fields.length > 1 ? fields[1] : null) {
      'w' => true,
      'b' => false,
      _ => throw FormatException('Side to move must be "w" or "b"', fen),
    };
  }

  static List<List<ChessPiece?>> _parsePlacement(String placement) {
    final board = [
      for (final rank in placement.split('/')) _parseRank(rank),
    ];
    if (board.length != 8 || board.any((rank) => rank.length != 8)) {
      throw FormatException('The board must be 8 by 8', placement);
    }
    for (final king in const ['K', 'k']) {
      if (king.allMatches(placement).length != 1) {
        throw FormatException('Each side needs exactly one king', placement);
      }
    }
    return board;
  }

  static List<ChessPiece?> _parseRank(String rank) {
    final squares = <ChessPiece?>[];
    for (final letter in rank.split('')) {
      final emptySquares = int.tryParse(letter);
      if (emptySquares != null) {
        squares.addAll(List.filled(emptySquares, null));
        continue;
      }
      final type = _pieceLetters[letter.toLowerCase()];
      if (type == null) throw FormatException('Unknown piece', letter);
      squares
          .add(ChessPiece(type: type, isWhite: letter == letter.toUpperCase()));
    }
    return squares;
  }
}
