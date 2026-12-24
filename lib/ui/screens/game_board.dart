import 'package:chess/constants/colors.dart';
import 'package:chess/methods/methods.dart';
import 'package:chess/ui/widgets/dead_piece.dart';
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

    // CHECK IF ITS CHECKMATE!
    if (isCheckMate(!whiteTurn)) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("CHECK MATE!"),
          actions: [
            TextButton(
              onPressed: resetGame,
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
  bool simulatedMoveIsSafe(ChessPiece piece, int startRow, int startColumn, int endRow, int endColumn) {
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
    Navigator.pop(context);
    _initializeBoard();
    checkStatus = false;
    whiteCaptures.clear();
    blackCaptures.clear();
    whiteKingPosition = [7, 4];
    blackKingPosition = [0, 4];
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CustomColors.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // WHITE CAPTURES
            Expanded(
              child: GridView.builder(
                itemCount: whiteCaptures.length,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8),
                itemBuilder: (context, index) => DeadPiece(
                    imagePath: whiteCaptures[index].imagePath, isWhite: true),
              ),
            ),
            // GAME STATUS
            Text(checkStatus ? "CHECK" : ""),
            // GAME BOARD
            Expanded(
              flex: 3,
              child: GridView.builder(
                  itemCount: 8 * 8,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 8),
                  itemBuilder: (context, index) {
                    // Get position of this square
                    int row = index ~/ 8;
                    int column = index % 8;

                    // Check if square is selected
                    bool isSelected =
                        selectedRow == row && selectedColumn == column;

                    //Check if this square is a valid move
                    bool isValidMove = false;
                    for (var position in validMoves) {
                      if (position[0] == row && position[1] == column) {
                        isValidMove = true;
                      }
                    }

                    return Square(
                      isWhite: isWhite(index),
                      piece: board[row][column],
                      isSelected: isSelected,
                      isValidMove: isValidMove,
                      onTap: () => pieceSelected(row, column),
                    );
                  }),
            ),
            // BLACK CAPTURES
            Expanded(
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                itemCount: blackCaptures.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8),
                itemBuilder: (context, index) => DeadPiece(
                    imagePath: blackCaptures[index].imagePath, isWhite: false),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
