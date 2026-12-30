import 'package:flame_audio/flame_audio.dart';

import '../models/alarm_config.dart';

/// Plays the alarm tone from inside the app, used where the platform hands
/// the ringing over to the app once it is on screen (iOS, browser preview).
///
/// [play] is called on every rebuild, so starting is guarded: only one
/// player ever exists, and [stop] also stops one that is still starting.
class AlarmTone {
  AudioPlayer? _player;
  AlarmSound? _sound;

  /// Bumped by every play/stop; a player that finishes starting under an
  /// older generation is stopped straight away.
  int _gen = 0;

  Future<void> play(AlarmSound sound) async {
    if (_sound == sound) return; // playing or starting already
    await stop();
    _sound = sound;
    final gen = ++_gen;
    final player = await FlameAudio.loop(sound.inAppFile, volume: 1);
    if (gen != _gen) {
      await player.stop();
      await player.dispose();
      return;
    }
    _player = player;
  }

  Future<void> stop() async {
    _gen++;
    final p = _player;
    _player = null;
    _sound = null;
    await p?.stop();
    await p?.dispose();
  }
}
