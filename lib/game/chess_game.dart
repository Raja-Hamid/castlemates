import 'package:chess/game/piece.dart';

/// A square on the board. Row 0 is Black's back rank, row 7 is White's.
typedef BoardSquare = ({int row, int column});

extension BoardSquareName on BoardSquare {
  /// The algebraic name, e.g. "e4".
  String get name => '${'abcdefgh'[column]}${8 - row}';
}

/// A move from one square to another. Castling is the king's move; [promoteTo]
/// is set only when a pawn reaches the last row.
typedef ChessMove = ({
  BoardSquare from,
  BoardSquare to,
  ChessPieceType? promoteTo,
});

extension ChessMoveNotation on ChessMove {
  /// The move as its two squares and any promotion, e.g. "e2e4" or "b7a8q".
  String get notation =>
      '${from.name}${to.name}${ChessGame._letterOf(promoteTo)}';
}

enum GameStatus {
  playing,
  checkmate,
  stalemate,
  insufficientMaterial,
  threefoldRepetition,
  fiftyMoveRule,
}

/// The rules and state of one game, independent of any UI.
class ChessGame {
  static const String _startPosition =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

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

  /// The pieces a pawn may become on the last row.
  static const promotionChoices = [
    ChessPieceType.queen,
    ChessPieceType.rook,
    ChessPieceType.bishop,
    ChessPieceType.knight,
  ];

  static const _kingColumn = 4;

  /// Where each castling letter of a FEN string has its rook.
  static const Map<String, BoardSquare> _castlingRookSquares = {
    'K': (row: 7, column: 7),
    'Q': (row: 7, column: 0),
    'k': (row: 0, column: 7),
    'q': (row: 0, column: 0),
  };

  static const _pieceLetters = {
    'p': ChessPieceType.pawn,
    'n': ChessPieceType.knight,
    'b': ChessPieceType.bishop,
    'r': ChessPieceType.rook,
    'q': ChessPieceType.queen,
    'k': ChessPieceType.king,
  };

  /// The position the game started from.
  final String _startFen;
  final List<ChessMove> _moves;

  final List<List<ChessPiece?>> _board;
  final List<ChessPiece> _captured;
  ChessPieceType? _lastCaptured;
  bool _whiteTurn;

  /// The corners whose rook may still castle: neither it nor its king has
  /// moved.
  final Set<BoardSquare> _castlingRooks;

  /// The square a pawn has just jumped over, where it can be captured.
  BoardSquare? _enPassantTarget;

  /// Turns by either side since the last capture or pawn move.
  int _quietTurns;

  /// How often each position has occurred since the last capture or pawn
  /// move. Earlier positions can never occur again.
  final Map<String, int> _positionCounts;

  late bool _isCheck;
  late GameStatus _status;

  /// A new game from the standard starting position.
  ChessGame() : this.fromFen(_startPosition);

  /// Reads a FEN string. The fields after the side to move may be left out,
  /// meaning no castling, no en passant and no quiet turns.
  ChessGame.fromFen(String fen) : this._fromFields(fen, fen.split(' '));

  /// Plays [moves], written as [ChessMoveNotation.notation], from the standard
  /// starting position. Throws a [FormatException] if one cannot be played.
  factory ChessGame.fromMoves(Iterable<String> moves) {
    final game = ChessGame();
    for (final notation in moves) {
      final move = _parseMove(notation);
      if (!game.move(move.from, move.to, promoteTo: move.promoteTo)) {
        throw FormatException('Not a legal move', notation);
      }
    }
    return game;
  }

  ChessGame._fromFields(this._startFen, List<String> fields)
    : _moves = [],
      _board = _parsePlacement(fields[0]),
      _captured = [],
      _whiteTurn = _parseWhiteTurn(_field(fields, 1)),
      _castlingRooks = _parseCastling(_field(fields, 2)),
      _enPassantTarget = _parseSquare(_field(fields, 3)),
      _quietTurns = int.parse(_field(fields, 4, orElse: '0')),
      _positionCounts = {} {
    _checkCastlingRooks();
    _checkEnPassantTarget();
    _countPosition();
    _updateStatus();
  }

  /// An independent copy of [other].
  ChessGame.copy(ChessGame other)
    : _startFen = other._startFen,
      _moves = [...other._moves],
      _board = [
        for (final row in other._board) [...row],
      ],
      _captured = [...other._captured],
      _lastCaptured = other._lastCaptured,
      _whiteTurn = other._whiteTurn,
      _castlingRooks = {...other._castlingRooks},
      _enPassantTarget = other._enPassantTarget,
      _quietTurns = other._quietTurns,
      _positionCounts = {...other._positionCounts},
      _isCheck = other._isCheck,
      _status = other._status;

  bool get isWhiteTurn => _whiteTurn;

  /// Whether any move has been played.
  bool get hasStarted => _moves.isNotEmpty;

  /// Every move played, oldest first.
  List<ChessMove> get moves => List.unmodifiable(_moves);

  ChessMove? get lastMove => _moves.lastOrNull;

  /// What the last move captured, if anything.
  ChessPieceType? get lastCaptured => _lastCaptured;

  /// The game as it was before its last move, as a new object. Throws a
  /// [StateError] if no move has been played.
  ChessGame beforeLastMove() {
    if (_moves.isEmpty) throw StateError('No move has been played');
    // Replaying restores everything a position depends on, such as castling
    // rights and how often each position has occurred.
    final game = ChessGame.fromFen(_startFen);
    for (final move in _moves.take(_moves.length - 1)) {
      game.move(move.from, move.to, promoteTo: move.promoteTo);
    }
    return game;
  }

  /// Whether the side to move is in check (also true at checkmate).
  bool get isCheck => _isCheck;

  GameStatus get status => _status;

  /// Whose moment it is: the side to move, or the winner after checkmate.
  bool get isWhitesMoment =>
      status == GameStatus.checkmate ? !isWhiteTurn : isWhiteTurn;

  bool get isOver => _status != GameStatus.playing;

  /// The captured pieces of one side, in the order they were taken.
  List<ChessPiece> capturedPieces({required bool white}) => [
    ..._captured.where((piece) => piece.isWhite == white),
  ];

  ChessPiece? pieceAt(BoardSquare square) => _board[square.row][square.column];

  /// The squares the piece on [from] may move to. Castling is a king move of
  /// two columns. Empty if the game is over, the square is empty or its piece
  /// belongs to the side that is not to move.
  List<BoardSquare> legalMovesFrom(BoardSquare from) =>
      isOver ? [] : _legalMovesFrom(from);

  /// Whether moving from [from] to [to] takes a pawn to the last row, so that
  /// [move] needs a piece to promote it to.
  bool isPromotion(BoardSquare from, BoardSquare to) =>
      pieceAt(from)?.type == ChessPieceType.pawn &&
      (to.row == 0 || to.row == 7);

  /// Plays a move and passes the turn. Returns false, changing nothing, if
  /// the move is not legal or if [promoteTo] is not one of the
  /// [promotionChoices] when the move is a promotion.
  bool move(BoardSquare from, BoardSquare to, {ChessPieceType? promoteTo}) {
    if (!legalMovesFrom(from).contains(to)) return false;
    final promotes = isPromotion(from, to);
    if (promotes && !promotionChoices.contains(promoteTo)) return false;

    final piece = pieceAt(from)!;
    final isPawn = piece.type == ChessPieceType.pawn;
    final captureSquare = _captureSquare(from, to);
    final captured = pieceAt(captureSquare);

    _put(captureSquare, null);
    _put(from, null);
    _put(
      to,
      promotes ? ChessPiece(type: promoteTo!, isWhite: piece.isWhite) : piece,
    );
    if (_isCastling(from, to, piece)) _moveCastlingRook(from, to);
    if (captured != null) _captured.add(captured);
    _lastCaptured = captured?.type;

    _castlingRooks.removeWhere(
      (rook) =>
          rook == from ||
          rook == to ||
          (piece.type == ChessPieceType.king && rook.row == from.row),
    );
    _enPassantTarget = isPawn && (to.row - from.row).abs() == 2
        ? (row: (from.row + to.row) ~/ 2, column: from.column)
        : null;
    _whiteTurn = !_whiteTurn;
    _moves.add((from: from, to: to, promoteTo: promotes ? promoteTo : null));

    if (isPawn || captured != null) {
      _quietTurns = 0;
      _positionCounts.clear();
    } else {
      _quietTurns++;
    }
    _countPosition();
    _updateStatus();
    return true;
  }

  void _updateStatus() {
    _isCheck = _isKingAttacked(white: _whiteTurn);
    _status = _findStatus();
  }

  GameStatus _findStatus() {
    // Checkmate counts even if the same move would also bring a draw.
    if (!_allSquares.any((square) => _legalMovesFrom(square).isNotEmpty)) {
      return _isCheck ? GameStatus.checkmate : GameStatus.stalemate;
    }
    if (_hasInsufficientMaterial()) return GameStatus.insufficientMaterial;
    if (_positionCounts[_positionKey()]! >= 3) {
      return GameStatus.threefoldRepetition;
    }
    if (_quietTurns >= 100) return GameStatus.fiftyMoveRule;
    return GameStatus.playing;
  }

  /// Whether no sequence of moves could lead to checkmate: only the kings are
  /// left, or the kings with one knight, or with bishops that all stand on
  /// squares of the same colour.
  bool _hasInsufficientMaterial() {
    var knights = 0;
    final bishopSquareColours = <int>{};
    for (final square in _allSquares) {
      switch (pieceAt(square)?.type) {
        case null || ChessPieceType.king:
          break;
        case ChessPieceType.knight:
          knights++;
        case ChessPieceType.bishop:
          bishopSquareColours.add((square.row + square.column) % 2);
        case ChessPieceType.pawn || ChessPieceType.rook || ChessPieceType.queen:
          return false;
      }
    }
    return knights + bishopSquareColours.length <= 1;
  }

  void _countPosition() =>
      _positionCounts.update(_positionKey(), (n) => n + 1, ifAbsent: () => 1);

  /// Equal for two positions if the same pieces stand on the same squares and
  /// the same side has the same moves.
  String _positionKey() {
    final key = StringBuffer(_whiteTurn ? 'w' : 'b');
    for (final square in _allSquares) {
      final piece = pieceAt(square);
      key.write(
        piece == null
            ? '.'
            : String.fromCharCode((piece.isWhite ? 65 : 97) + piece.type.index),
      );
    }
    for (final rook in _castlingRookSquares.values) {
      key.write(_castlingRooks.contains(rook) ? '1' : '0');
    }
    if (_canCaptureEnPassant()) key.write(_enPassantTarget!.column);
    return key.toString();
  }

  bool _canCaptureEnPassant() {
    final target = _enPassantTarget;
    if (target == null) return false;
    final backward = -_forward(white: _whiteTurn);
    return const [-1, 1].any((side) {
      final from = _offset(target, backward, side);
      return from != null &&
          pieceAt(from)?.type == ChessPieceType.pawn &&
          _legalMovesFrom(from).contains(target);
    });
  }

  List<BoardSquare> _legalMovesFrom(BoardSquare from) {
    final piece = pieceAt(from);
    if (piece == null || piece.isWhite != _whiteTurn) return [];
    return [
      for (final to in _candidateMoves(from, piece))
        if (_keepsKingSafe(from, to)) to,
    ];
  }

  /// Tries a move on the board, then takes it back. The castling rook and the
  /// promoted piece are left out, as neither can affect the mover's own king.
  bool _keepsKingSafe(BoardSquare from, BoardSquare to) {
    final piece = pieceAt(from)!;
    final captureSquare = _captureSquare(from, to);
    final captured = pieceAt(captureSquare);

    _put(captureSquare, null);
    _put(from, null);
    _put(to, piece);
    final isSafe = !_isKingAttacked(white: piece.isWhite);
    _put(to, null);
    _put(from, piece);
    _put(captureSquare, captured);
    return isSafe;
  }

  /// The square whose piece a move captures. It is [to], except en passant.
  BoardSquare _captureSquare(BoardSquare from, BoardSquare to) {
    final isEnPassant =
        to == _enPassantTarget &&
        from.column != to.column &&
        pieceAt(from)?.type == ChessPieceType.pawn;
    return isEnPassant ? (row: from.row, column: to.column) : to;
  }

  static bool _isCastling(BoardSquare from, BoardSquare to, ChessPiece piece) =>
      piece.type == ChessPieceType.king && (to.column - from.column).abs() == 2;

  /// Puts the rook on the square the castling king passed over.
  void _moveCastlingRook(BoardSquare kingFrom, BoardSquare kingTo) {
    final corner = (
      row: kingFrom.row,
      column: kingTo.column > kingFrom.column ? 7 : 0,
    );
    final passed = (
      row: kingFrom.row,
      column: (kingFrom.column + kingTo.column) ~/ 2,
    );
    _put(passed, pieceAt(corner));
    _put(corner, null);
  }

  /// How [piece] can move from [from], ignoring whether its king is left in
  /// check.
  List<BoardSquare> _candidateMoves(BoardSquare from, ChessPiece piece) =>
      switch (piece.type) {
        ChessPieceType.pawn => _pawnMoves(from, piece),
        ChessPieceType.knight => _stepMoves(from, piece, _knightJumps),
        ChessPieceType.king => [
          ..._stepMoves(from, piece, _allSteps),
          ..._castlingMoves(from, piece),
        ],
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
      if (diagonal == null) continue;
      final target = pieceAt(diagonal);
      if (diagonal == _enPassantTarget ||
          (target != null && target.isWhite != pawn.isWhite)) {
        moves.add(diagonal);
      }
    }
    return moves;
  }

  /// Castling needs empty squares between king and rook, and a king that does
  /// not start on, pass over or (checked for every move) reach an attacked
  /// square.
  List<BoardSquare> _castlingMoves(BoardSquare from, ChessPiece king) {
    final rooks = _castlingRooks.where(
      (rook) => rook.row == from.row && pieceAt(rook)?.isWhite == king.isWhite,
    );
    if (rooks.isEmpty || _isAttacked(from, byWhite: !king.isWhite)) return [];

    final moves = <BoardSquare>[];
    for (final rook in rooks) {
      final side = rook.column > from.column ? 1 : -1;
      var between = _offset(from, 0, side)!;
      while (between != rook && pieceAt(between) == null) {
        between = _offset(between, 0, side)!;
      }
      if (between == rook &&
          !_isAttacked(_offset(from, 0, side)!, byWhite: !king.isWhite)) {
        moves.add(_offset(from, 0, 2 * side)!);
      }
    }
    return moves;
  }

  List<BoardSquare> _stepMoves(
    BoardSquare from,
    ChessPiece piece,
    List<(int, int)> steps,
  ) {
    final moves = <BoardSquare>[];
    for (final (rows, columns) in steps) {
      final to = _offset(from, rows, columns);
      if (to != null && pieceAt(to)?.isWhite != piece.isWhite) moves.add(to);
    }
    return moves;
  }

  List<BoardSquare> _slideMoves(
    BoardSquare from,
    ChessPiece piece,
    List<(int, int)> directions,
  ) {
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
    final king = _allSquares.firstWhere(
      (square) => _holds(square, ChessPieceType.king, white: white),
    );
    return _isAttacked(king, byWhite: !white);
  }

  /// Whether a side attacks [target], whatever stands on it. Looks outward
  /// from the target for a piece that could reach it.
  bool _isAttacked(BoardSquare target, {required bool byWhite}) {
    bool isAttacker(BoardSquare? square, ChessPieceType type) =>
        square != null && _holds(square, type, white: byWhite);

    bool isSteppedOn(List<(int, int)> steps, ChessPieceType type) => steps.any(
      (step) => isAttacker(_offset(target, step.$1, step.$2), type),
    );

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

  bool _holds(BoardSquare square, ChessPieceType type, {required bool white}) {
    final piece = pieceAt(square);
    return piece?.type == type && piece?.isWhite == white;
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
      for (var column = 0; column < 8; column++) (row: row, column: column),
  ];

  static String _field(List<String> fields, int index, {String orElse = '-'}) =>
      index < fields.length ? fields[index] : orElse;

  static bool _parseWhiteTurn(String field) => switch (field) {
    'w' => true,
    'b' => false,
    _ => throw FormatException('Side to move must be "w" or "b"', field),
  };

  static Set<BoardSquare> _parseCastling(String field) => {
    if (field != '-')
      for (final letter in field.split(''))
        _castlingRookSquares[letter] ??
            (throw FormatException('Unknown castling right', field)),
  };

  static String _letterOf(ChessPieceType? type) => _pieceLetters.entries
      .where((entry) => entry.value == type)
      .map((entry) => entry.key)
      .join();

  static ChessMove _parseMove(String notation) {
    if (!RegExp(r'^([a-h][1-8]){2}[nbrq]?$').hasMatch(notation)) {
      throw FormatException('Not a move', notation);
    }
    return (
      from: _parseSquare(notation.substring(0, 2))!,
      to: _parseSquare(notation.substring(2, 4))!,
      promoteTo: _pieceLetters[notation.substring(4)],
    );
  }

  static BoardSquare? _parseSquare(String field) {
    if (field == '-') return null;
    if (!RegExp(r'^[a-h][1-8]$').hasMatch(field)) {
      throw FormatException('Not a square', field);
    }
    return (
      row: 8 - int.parse(field[1]),
      column: field.codeUnitAt(0) - 'a'.codeUnitAt(0),
    );
  }

  void _checkCastlingRooks() {
    for (final rook in _castlingRooks) {
      final isWhite = rook.row == 7;
      final king = (row: rook.row, column: _kingColumn);
      if (!_holds(rook, ChessPieceType.rook, white: isWhite) ||
          !_holds(king, ChessPieceType.king, white: isWhite)) {
        throw const FormatException(
          'Castling needs the king and rook on their starting squares',
        );
      }
    }
  }

  void _checkEnPassantTarget() {
    final target = _enPassantTarget;
    if (target == null) return;
    final forward = _forward(white: _whiteTurn);
    final isValid =
        target.row == (_whiteTurn ? 2 : 5) &&
        pieceAt(target) == null &&
        _holds(
          _offset(target, -forward, 0)!,
          ChessPieceType.pawn,
          white: !_whiteTurn,
        );
    if (!isValid) {
      throw const FormatException('No pawn can be captured en passant there');
    }
  }

  static List<List<ChessPiece?>> _parsePlacement(String placement) {
    final board = [for (final rank in placement.split('/')) _parseRank(rank)];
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
      squares.add(
        ChessPiece(type: type, isWhite: letter == letter.toUpperCase()),
      );
    }
    return squares;
  }
}
