import 'package:chess/game/chess_game.dart';
import 'package:chess/storage/saved_game.dart';
import 'package:chess/ui/screens/game_board.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MyApp(game: await SavedGame().load()));
}

class MyApp extends StatelessWidget {
  /// The game to continue, or null for a new one.
  final ChessGame? game;

  const MyApp({super.key, this.game});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Castlemates",
      debugShowCheckedModeBanner: false,
      home: GameBoard(initialGame: game),
    );
  }
}
