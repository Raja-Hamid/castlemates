import 'dart:math';

import 'package:chess/constants/colors.dart';
import 'package:chess/methods/methods.dart';
import 'package:chess/ui/widgets/capture_tray.dart';
import 'package:chess/ui/widgets/piece.dart';
import 'package:chess/ui/widgets/square.dart';
import 'package:flutter/material.dart';

class GameBoard extends StatefulWidget {
  const GameBoard({super.key});

  @override
  State<GameBoard> createState() => _GameBoardState();
}

class _GameBoardState extends State<GameBoard> {
  late List<List<ChessPiece?>> board;
  ChessPiece? selectedPiece;
  int selectedRow = -1;
  int selectedColumn = -1;

  // White Captured Pieces
  List<ChessPiece> whiteCaptures = [];

  // Black Captured Pieces
  List<ChessPiece> blackCaptures = [];

  List<List<int>> validMoves = [];

  // WHOSE TURN IT IS
  bool whiteTurn = true;

  // INITIAL POSITIONS OF KINGS
  List<int> whiteKingPosition = [7, 4];
  List<int> blackKingPosition = [0, 4];
  bool checkStatus = false;

  // GAME PROGRESS
  bool gameStarted = false;
  bool gameOver = false;

  @override
  void initState() {
    super.initState();
    _initializeBoard();
  }

  void _initializeBoard() {
    List<List<ChessPiece?>> newBoard =
        List.generate(8, (index) => List.generate(8, (index) => null));

    // PAWNS
    for (int i = 0; i < 8; i++) {
      newBoard[1][i] = ChessPiece(
          type: ChessPieceType.pawn,
          isWhite: false,
          imagePath: 'assets/images/Chess Icons/Pawn.svg');

      newBoard[6][i] = ChessPiece(
          type: ChessPieceType.pawn,
          isWhite: true,
          imagePath: 'assets/images/Chess Icons/Pawn.svg');
    }

    // ROOKS
    newBoard[0][0] = ChessPiece(
        type: ChessPieceType.rook,
        isWhite: false,
        imagePath: 'assets/images/Chess Icons/Rook.svg');

    newBoard[0][7] = ChessPiece(
        type: ChessPieceType.rook,
        isWhite: false,
        imagePath: 'assets/images/Chess Icons/Rook.svg');

    newBoard[7][0] = ChessPiece(
        type: ChessPieceType.rook,
        isWhite: true,
        imagePath: 'assets/images/Chess Icons/Rook.svg');

    newBoard[7][7] = ChessPiece(
        type: ChessPieceType.rook,
        isWhite: true,
        imagePath: 'assets/images/Chess Icons/Rook.svg');

    // KNIGHTS
    newBoard[0][1] = ChessPiece(
        type: ChessPieceType.knight,
        isWhite: false,
        imagePath: 'assets/images/Chess Icons/Knight.svg');

    newBoard[0][6] = ChessPiece(
        type: ChessPieceType.knight,
        isWhite: false,
        imagePath: 'assets/images/Chess Icons/Knight.svg');

    newBoard[7][1] = ChessPiece(
        type: ChessPieceType.knight,
        isWhite: true,
        imagePath: 'assets/images/Chess Icons/Knight.svg');

    newBoard[7][6] = ChessPiece(
        type: ChessPieceType.knight,
        isWhite: true,
        imagePath: 'assets/images/Chess Icons/Knight.svg');

    // BISHOPS
    newBoard[0][2] = ChessPiece(
        type: ChessPieceType.bishop,
        isWhite: false,
        imagePath: 'assets/images/Chess Icons/Bishop.svg');

    newBoard[0][5] = ChessPiece(
        type: ChessPieceType.bishop,
        isWhite: false,
        imagePath: 'assets/images/Chess Icons/Bishop.svg');

    newBoard[7][2] = ChessPiece(
        type: ChessPieceType.bishop,
        isWhite: true,
        imagePath: 'assets/images/Chess Icons/Bishop.svg');

    newBoard[7][5] = ChessPiece(
        type: ChessPieceType.bishop,
        isWhite: true,
        imagePath: 'assets/images/Chess Icons/Bishop.svg');

    // QUEENS
    newBoard[0][3] = ChessPiece(
        type: ChessPieceType.queen,
        isWhite: false,
        imagePath: 'assets/images/Chess Icons/Queen.svg');

    newBoard[7][3] = ChessPiece(
        type: ChessPieceType.queen,
        isWhite: true,
        imagePath: 'assets/images/Chess Icons/Queen.svg');

    // KINGS
    newBoard[0][4] = ChessPiece(
        type: ChessPieceType.king,
        isWhite: false,
        imagePath: 'assets/images/Chess Icons/King.svg');

    newBoard[7][4] = ChessPiece(
        type: ChessPieceType.king,
        isWhite: true,
        imagePath: 'assets/images/Chess Icons/King.svg');

    board = newBoard;
  }

  void pieceSelected(int row, int column) {
    if (gameOver) return;

    setState(() {
      // No piece Selected yet First Selection
      if (selectedPiece == null && board[row][column] != null) {
        if (board[row][column]!.isWhite == whiteTurn) {
          selectedPiece = board[row][column];
          selectedRow = row;
          selectedColumn = column;
        }
      }
      // Piece Already selected but user can select another one
      else if (board[row][column] != null &&
          board[row][column]!.isWhite == selectedPiece!.isWhite) {
        selectedPiece = board[row][column];
        selectedRow = row;
        selectedColumn = column;
      } else if (selectedPiece != null &&
          validMoves
              .any((element) => element[0] == row && element[1] == column)) {
        movePiece(row, column);
      }

      // If a Piece is selected calculate its valid Moves
      validMoves = calculateRealValidMoves(
          selectedRow, selectedColumn, selectedPiece, true);
    });
  }

  // RAW VALID MOVES
  List<List<int>> calculateRawValidMoves(
      int row, int column, ChessPiece? piece) {
    List<List<int>> candidateMoves = [];

    if (piece == null) {
      return [];
    }

    int direction = piece.isWhite ? -1 : 1;

    switch (piece.type) {
      case ChessPieceType.pawn:
        // Pawns move forward if square isn't occupied
        if (isInBoard(row + direction, column) &&
            board[row + direction][column] == null) {
          candidateMoves.add([row + direction, column]);
        }

        // Pawns move forward if they are at initial position
        if ((row == 1 && !piece.isWhite) || (row == 6 && piece.isWhite)) {
          if (isInBoard(row + 2 * direction, column) &&
              board[row + 2 * direction][column] == null &&
              board[row + direction][column] == null) {
            candidateMoves.add([row + 2 * direction, column]);
          }
        }

        // Pawns kill Diagonally
        if (isInBoard(row + direction, column - 1) &&
            board[row + direction][column - 1] != null &&
            board[row + direction][column - 1]!.isWhite != piece.isWhite) {
          candidateMoves.add([row + direction, column - 1]);
        }
        if (isInBoard(row + direction, column + 1) &&
            board[row + direction][column + 1] != null &&
            board[row + direction][column + 1]!.isWhite != piece.isWhite) {
          candidateMoves.add([row + direction, column + 1]);
        }
        break;

      case ChessPieceType.rook:
        // Directions
        var directions = [
          [-1, 0], // UP
          [1, 0], // DOWN
          [0, -1], // LEFT
          [0, 1] // LEFT
        ];

        for (var direction in directions) {
          var i = 1;
          while (true) {
            var newRow = row + i * direction[0];
            var newColumn = column + i * direction[1];
            if (!isInBoard(newRow, newColumn)) {
              break;
            }
            if (board[newRow][newColumn] != null) {
              if (board[newRow][newColumn]!.isWhite != piece.isWhite) {
                candidateMoves.add([newRow, newColumn]); // KILLING
              }
              break; // BLOCKED
            }
            candidateMoves.add([newRow, newColumn]);
            i++;
          }
        }

        break;
      case ChessPieceType.knight:

        // Possible L shapes for Knight
        var knightMoves = [
          [-2, -1],
          [-2, 1],
          [-1, -2],
          [-1, 2],
          [1, -2],
          [1, 2],
          [2, -1],
          [2, 1],
        ];

        for (var move in knightMoves) {
          var newRow = row + move[0];
          var newColumn = column + move[1];

          if (!isInBoard(newRow, newColumn)) {
            continue;
          }
          if (board[newRow][newColumn] != null) {
            if (board[newRow][newColumn]!.isWhite != piece.isWhite) {
              candidateMoves.add([newRow, newColumn]); // KILL
            }
            continue; // BLOCKED
          }
          candidateMoves.add([newRow, newColumn]);
        }
        break;

      case ChessPieceType.bishop:
        // Diagonal Direction
        var directions = [
          [-1, -1], // UP Left
          [-1, 1], // UP Right
          [1, -1], // DOWN Left
          [1, 1], // DOWN Right
        ];

        for (var direction in directions) {
          var i = 1;
          while (true) {
            var newRow = row + i * direction[0];
            var newColumn = column + i * direction[1];

            if (!isInBoard(newRow, newColumn)) {
              break;
            }
            if (board[newRow][newColumn] != null) {
              if (board[newRow][newColumn]!.isWhite != piece.isWhite) {
                candidateMoves.add([newRow, newColumn]); // KILL
              }
              break; // BLOCKED
            }
            candidateMoves.add([newRow, newColumn]);
            i++;
          }
        }
        break;

      case ChessPieceType.queen:
        // All EIGHT Directions
        var directions = [
          [-1, 0], // UP
          [1, 0], // DOWN
          [0, -1], // LEFT
          [0, 1], // RIGHT
          [-1, -1], // UP LEFT
          [-1, 1], // UP RIGHT
          [1, -1], // DOWN LEFT
          [1, 1], // DOWN RIGHT
        ];

        for (var direction in directions) {
          var i = 1;
          while (true) {
            var newRow = row + i * direction[0];
            var newColumn = column + i * direction[1];
            if (!isInBoard(newRow, newColumn)) {
              break;
            }
            if (board[newRow][newColumn] != null) {
              if (board[newRow][newColumn]!.isWhite != piece.isWhite) {
                candidateMoves.add([newRow, newColumn]); // KILL
              }
              break; // BLOCKED
            }
            candidateMoves.add([newRow, newColumn]);
            i++;
          }
        }
        break;

      case ChessPieceType.king:
        // All EIGHT Directions
        var directions = [
          [-1, 0], // UP
          [1, 0], // DOWN
          [0, -1], // LEFT
          [0, 1], // RIGHT
          [-1, -1], // UP LEFT
          [-1, 1], // UP RIGHT
          [1, -1], // DOWN LEFT
          [1, 1], // DOWN RIGHT
        ];

        for (var direction in directions) {
          var newRow = row + direction[0];
          var newColumn = column + direction[1];

          if (!isInBoard(newRow, newColumn)) {
            continue;
          }
          if (board[newRow][newColumn] != null) {
            if (board[newRow][newColumn]!.isWhite != piece.isWhite) {
              candidateMoves.add([newRow, newColumn]); // KILL
            }
            continue; // BLOCKED
          }
          candidateMoves.add([newRow, newColumn]);
        }
        break;

      default:
    }

    return candidateMoves;
  }

  // REAL VALID MOVES
  List<List<int>> calculateRealValidMoves(
      int row, int column, ChessPiece? piece, bool checkSimulation) {
    List<List<int>> realValidMoves = [];
    List<List<int>> candidateMoves = calculateRawValidMoves(row, column, piece);

    // AFTER GENERATION OF ALL CANDIDATE MOVES, FILTER OUT ANY THAT WOULD RESULT IN CHECKMATE!
    if (checkSimulation) {
      for (var move in candidateMoves) {
        int endRow = move[0];
        int endCol = move[1];
        if (simulatedMoveIsSafe(piece!, row, column, endRow, endCol)) {
          realValidMoves.add(move);
        }
      }
    } else {
      realValidMoves = candidateMoves;
    }
    return realValidMoves;
  }

  // MOVES PIECE
  void movePiece(int newRow, int newColumn) {
    // IF NEW SPOT HAS AN ENEMY PIECE
    if (board[newRow][newColumn] != null) {
      // ADDING CAPTURED PIECE TO APPROPRIATE LIST
      var capturedPiece = board[newRow][newColumn];
      if (capturedPiece!.isWhite) {
        whiteCaptures.add(capturedPiece);
      } else {
        blackCaptures.add(capturedPiece);
      }
    }

    // CHECK PIECE BEING MOVED IN A KING
    if (selectedPiece!.type == ChessPieceType.king) {
      // UPDATE THE APPROPRIATE KING POS
      if (selectedPiece!.isWhite) {
        whiteKingPosition = [newRow, newColumn];
      } else {
        blackKingPosition = [newRow, newColumn];
      }
    }

    // MOVING TO NEW SPOT AND CLEARING PREVIOUS SPOT
    board[newRow][newColumn] = selectedPiece;
    board[selectedRow][selectedColumn] = null;

    // Checkmate Checking
    if (isKingInCheck(!whiteTurn)) {
      checkStatus = true;
    } else {
      checkStatus = false;
    }

    // CLEAR SELECTION
    setState(() {
      selectedPiece = null;
      selectedRow = -1;
      selectedColumn = -1;
      validMoves = [];
    });

    gameStarted = true;

    // CHECK IF ITS CHECKMATE!
    if (isCheckMate(!whiteTurn)) {
      gameOver = true;
      // READ NOW: THE DIALOG IS BUILT AFTER THE TURN CHANGES BELOW
      final winner = whiteTurn ? "White" : "Black";
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: const Text("CHECKMATE!"),
          content: Text("$winner wins"),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                resetGame();
              },
              child: const Text("Play Again"),
            )
          ],
        ),
      );
    }

    // CHANGE TURN
    whiteTurn = !whiteTurn;
  }

  // IS KING IN CHECK
  bool isKingInCheck(bool king) {
    List<int> kingPosition = king ? whiteKingPosition : blackKingPosition;

    for (int i = 0; i < 8; i++) {
      for (int j = 0; j < 8; j++) {
        if (board[i][j] == null || board[i][j]!.isWhite == king) {
          continue;
        }
        List<List<int>> pieceValidMoves =
            calculateRealValidMoves(i, j, board[i][j], false);

        if (pieceValidMoves.any((move) =>
            move[0] == kingPosition[0] && move[1] == kingPosition[1])) {
          return true;
        }
      }
    }
    return false;
  }

  // SIMULATED CHECKMATE MOVE!
  bool simulatedMoveIsSafe(ChessPiece piece, int startRow, int startColumn,
      int endRow, int endColumn) {
    // SAVE CURRENT BOARD STATE
    ChessPiece? originalDestinationPiece = board[endRow][endColumn];

    // IF PIECE IS KING, SAVE ITS POSITION AND UPDATE THE NEW ONE
    List<int>? originalKingPosition;
    if (piece.type == ChessPieceType.king) {
      originalKingPosition =
          piece.isWhite ? whiteKingPosition : blackKingPosition;

      // UPDATE KING POSITION
      if (piece.isWhite) {
        whiteKingPosition = [endRow, endColumn];
      } else {
        blackKingPosition = [endRow, endColumn];
      }
    }

    // SIMULATE THE MOVE
    board[endRow][endColumn] = piece;
    board[startRow][startColumn] = null;

    // CHECK IF KING IS UNDER ATTACK
    bool kingInCheck = isKingInCheck(piece.isWhite);

    // RESTORE BOARD TO ORIGINAL STATE
    board[startRow][startColumn] = piece;
    board[endRow][endColumn] = originalDestinationPiece;

    // IF PIECE WAS KING RESTORE IT TO ORIGINAL POSITION
    if (piece.type == ChessPieceType.king) {
      if (piece.isWhite) {
        whiteKingPosition = originalKingPosition!;
      } else {
        blackKingPosition = originalKingPosition!;
      }
    }

    // IF KING IS IN CHECK, SAFE MOVE = FALSE
    return !kingInCheck;
  }

  // IS IT CHECKMATE!
  bool isCheckMate(isWhiteKing) {
    // IF KING IS NOT IN CHECK, ITS NOT CHECK
    if (!isKingInCheck(isWhiteKing)) {
      return false;
    }

    // IF THERE IS AT LEAST ONE LEGAL MOVE FOR ANY PLAYER'S PIECE, ITS NOT CHECKMATE
    for (int i = 0; i < 8; i++) {
      for (int j = 0; j < 8; j++) {
        // SKIP EMPTY SQUARES AND PIECES OF OTHER COLOR
        if (board[i][j] == null || board[i][j]!.isWhite != isWhiteKing) {
          continue;
        }
        List<List<int>> pieceValidMoves =
            calculateRealValidMoves(i, j, board[i][j], true);

        // IF THIS PIECE HAS ANY VALID MOVES, ITS NOT CHECKMATE!
        if (pieceValidMoves.isNotEmpty) {
          return false;
        }
      }
    }
    // IF ABOVE CONDITIONS ARE FAILED, ITS CHECKMATE!
    return true;
  }

  // RESET TO NEW GAME
  void resetGame() {
    setState(() {
      _initializeBoard();
      selectedPiece = null;
      selectedRow = -1;
      selectedColumn = -1;
      validMoves = [];
      whiteTurn = true;
      checkStatus = false;
      gameStarted = false;
      gameOver = false;
      whiteCaptures.clear();
      blackCaptures.clear();
      whiteKingPosition = [7, 4];
      blackKingPosition = [0, 4];
    });
  }

  // NEW GAME BUTTON: ASK FIRST IF A GAME IS IN PROGRESS
  Future<void> _newGamePressed() async {
    if (gameStarted && !gameOver) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: const Text("Start a new game?"),
          content: const Text("The current game will be lost."),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text("Start New Game"),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    resetGame();
  }

  String get _statusText {
    if (gameOver) {
      // THE SIDE TO MOVE IS THE ONE THAT WAS MATED
      return whiteTurn ? "Checkmate: Black wins" : "Checkmate: White wins";
    }
    final turn = whiteTurn ? "White to move" : "Black to move";
    return checkStatus ? "$turn (check)" : turn;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CustomColors.backgroundColor,
      body: SafeArea(
        // LARGER TEXT WOULD PUSH THE BOARD OFF SMALL SCREENS
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 2,
          child: LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth > constraints.maxHeight
                    ? _buildWideLayout(constraints)
                    : _buildTallLayout(),
          ),
        ),
      ),
    );
  }

  // PORTRAIT: STATUS ON TOP, BOARD BETWEEN THE CAPTURE TRAYS
  Widget _buildTallLayout() {
    const double minTrayHeight = 40;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(child: _buildStatus(Alignment.centerLeft)),
              const SizedBox(width: 8),
              _buildNewGameButton(),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, constraints) {
            final boardSize = max(
                0.0,
                min(constraints.maxWidth,
                    constraints.maxHeight - 2 * minTrayHeight));
            return Column(
              children: [
                Expanded(child: CaptureTray(pieces: whiteCaptures)),
                _buildBoard(boardSize),
                Expanded(child: CaptureTray(pieces: blackCaptures)),
              ],
            );
          }),
        ),
      ],
    );
  }

  // LANDSCAPE, TABLET AND DESKTOP: BOARD WITH A SIDE PANEL
  Widget _buildWideLayout(BoxConstraints constraints) {
    const double minPanelWidth = 180;
    const double maxPanelWidth = 360;

    final boardSize = max(
        0.0, min(constraints.maxHeight, constraints.maxWidth - minPanelWidth));
    final panelWidth = min(maxPanelWidth, constraints.maxWidth - boardSize);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildBoard(boardSize),
        SizedBox(
          width: panelWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                Expanded(child: CaptureTray(pieces: whiteCaptures)),
                _buildStatus(Alignment.center),
                const SizedBox(height: 8),
                _buildNewGameButton(),
                Expanded(child: CaptureTray(pieces: blackCaptures)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ONE LINE, SHRUNK TO FIT, SO THE BOARD NEVER MOVES WHEN THE TEXT CHANGES
  Widget _buildStatus(Alignment alignment) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        _statusText,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildNewGameButton() {
    return OutlinedButton(
      onPressed: _newGamePressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Colors.white),
      ),
      child: const Text("New Game"),
    );
  }

  Widget _buildBoard(double size) {
    return SizedBox.square(
      dimension: size,
      child: GridView.builder(
          itemCount: 8 * 8,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 8),
          itemBuilder: (context, index) {
            // Get position of this square
            int row = index ~/ 8;
            int column = index % 8;

            // Check if square is selected
            bool isSelected = selectedRow == row && selectedColumn == column;

            //Check if this square is a valid move
            bool isValidMove =
                validMoves.any((move) => move[0] == row && move[1] == column);

            return Square(
              isWhite: isWhite(index),
              piece: board[row][column],
              isSelected: isSelected,
              isValidMove: isValidMove,
              onTap: () => pieceSelected(row, column),
            );
          }),
    );
  }
}
