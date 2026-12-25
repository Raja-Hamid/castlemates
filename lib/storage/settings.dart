import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How the players like to see the board, remembered on this device.
@immutable
class Settings {
  /// Whether the board turns to face whoever plays.
  final bool turnBoard;

  /// Whether the board is drawn flat, with the usual symbols for the pieces.
  final bool flatBoard;

  const Settings({this.turnBoard = true, this.flatBoard = false});

  static Future<Settings> load() async {
    try {
      final storage = SharedPreferencesAsync();
      return Settings(
        turnBoard: await storage.getBool('turnBoard') ?? true,
        flatBoard: await storage.getBool('flatBoard') ?? false,
      );
    } catch (error, stack) {
      _report(error, stack);
      return const Settings();
    }
  }

  Future<void> save() async {
    try {
      final storage = SharedPreferencesAsync();
      await storage.setBool('turnBoard', turnBoard);
      await storage.setBool('flatBoard', flatBoard);
    } catch (error, stack) {
      _report(error, stack);
    }
  }

  // The game goes on without them, so a failure is only reported.
  static void _report(Object error, StackTrace stack) =>
      debugPrint('Settings are unavailable: $error\n$stack');
}
