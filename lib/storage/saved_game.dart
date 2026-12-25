import 'package:chess/game/chess_game.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the current game on the device, as its list of moves.
///
/// Storage problems are reported but never stop the game being played.
class SavedGame {
  static const _key = 'moves';

  Future<void> _lastSave = Future.value();

  /// The game to continue, or a new one if none can be read.
  Future<ChessGame> load() async {
    try {
      final moves = await SharedPreferencesAsync().getStringList(_key);
      return ChessGame.fromMoves(moves ?? const []);
    } catch (error, stack) {
      _report(error, stack);
      return ChessGame();
    }
  }

  /// Saves [game] as it is now, after any earlier save has finished.
  Future<void> save(ChessGame game) {
    final moves = [for (final move in game.moves) move.notation];
    return _lastSave = _lastSave.then((_) async {
      try {
        await SharedPreferencesAsync().setStringList(_key, moves);
      } catch (error, stack) {
        _report(error, stack);
      }
    });
  }

  static void _report(Object error, StackTrace stack) =>
      debugPrint('The saved game could not be read or written: $error\n$stack');
}
