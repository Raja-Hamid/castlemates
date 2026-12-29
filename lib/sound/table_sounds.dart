import 'package:audioplayers/audioplayers.dart';
import 'package:chess/game/piece.dart';
import 'package:flutter/foundation.dart';

/// The sounds of the set, made by `tool/make_sounds.py`.
enum TableSound {
  landLight('land_light'),
  landMedium('land_medium'),
  landHeavy('land_heavy'),

  /// A piece lands where it captures another.
  capture('capture'),

  /// A captured piece is put down beside the board.
  aside('aside'),

  /// The king falls over.
  topple('topple');

  final String file;

  const TableSound(this.file);

  /// How a piece sounds when it is put down.
  static TableSound landing(ChessPieceType type) => switch (type) {
    ChessPieceType.pawn => landLight,
    ChessPieceType.knight ||
    ChessPieceType.bishop ||
    ChessPieceType.rook => landMedium,
    ChessPieceType.queen || ChessPieceType.king => landHeavy,
  };
}

/// Plays the sounds, or nothing at all where sound is unavailable.
///
/// They follow the silent switch of an iPhone and mix with music that is
/// already playing.
class TableSounds {
  /// How many of the same sound may overlap, as when a new game is set up.
  static const _voices = 3;

  final _players = <TableSound, List<AudioPlayer>>{};
  final _next = <TableSound, int>{};
  bool _disposed = false;

  Future<void> load() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
    } catch (error, stack) {
      _report(error, stack);
    }
    // Apart from each other, so that one that fails does not silence the rest.
    await Future.wait(TableSound.values.map(_loadVoices));
  }

  Future<void> _loadVoices(TableSound sound) async {
    for (var i = 0; i < _voices && !_disposed; i++) {
      final player = AudioPlayer()
        // It would ask for the position on every frame, and on Android never
        // stop, as short sounds do not report their end there.
        ..positionUpdater = null;
      try {
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource('sounds/${sound.file}.wav'));
      } catch (error, stack) {
        _report(error, stack);
        player.dispose().catchError(_report);
        return;
      }
      if (_disposed) {
        player.dispose().catchError(_report);
      } else {
        (_players[sound] ??= []).add(player);
      }
    }
  }

  Future<void> play(TableSound sound) async {
    final players = _players[sound];
    if (players == null || _disposed) return;
    final turn = _next[sound] ?? 0;
    _next[sound] = turn + 1;
    try {
      final player = players[turn % players.length];
      await player.stop();
      await player.resume();
    } catch (error, stack) {
      _report(error, stack);
    }
  }

  void dispose() {
    _disposed = true;
    for (final player in _players.values.expand((players) => players)) {
      player.dispose().catchError(_report);
    }
  }

  // The game goes on in silence, so a failure is only reported.
  static void _report(Object error, StackTrace stack) =>
      debugPrint('Sound is unavailable: $error\n$stack');
}
