import 'package:chess/constants/colors.dart';
import 'package:chess/game/chess_game.dart';
import 'package:chess/storage/saved_game.dart';
import 'package:chess/storage/settings.dart';
import 'package:chess/ui/screens/game_board.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final (game, settings) = await (SavedGame().load(), Settings.load()).wait;
  runApp(MyApp(game: game, settings: settings));
}

class MyApp extends StatelessWidget {
  /// The game to continue, or null for a new one.
  final ChessGame? game;
  final Settings settings;

  const MyApp({super.key, this.game, this.settings = const Settings()});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Castlemates",
      debugShowCheckedModeBanner: false,
      theme: _theme,
      builder: (context, app) {
        // Apple's Reduce Motion is a setting of its own.
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            disableAnimations: media.disableAnimations || media.reduceMotion,
          ),
          child: app!,
        );
      },
      home: GameBoard(initialGame: game, initialSettings: settings),
    );
  }

  static final ThemeData _theme = ThemeData(
    fontFamily: 'Gabarito',
    colorScheme: ColorScheme.fromSeed(
      seedColor: CustomColors.persimmon,
      primary: CustomColors.aubergine,
      onPrimary: CustomColors.cream,
      surface: CustomColors.cream,
      onSurface: CustomColors.aubergine,
      onSurfaceVariant: CustomColors.aubergine,
    ),
    textTheme: const TextTheme(
      // Who plays, in the colour of the room's opposite.
      headlineLarge: TextStyle(
        fontSize: 58,
        height: 1.05,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.4,
      ),
      titleLarge: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
      bodyMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
      labelLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    ),
  );
}
