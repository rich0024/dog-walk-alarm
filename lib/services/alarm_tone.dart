import 'package:flame_audio/flame_audio.dart';

import '../models/alarm_config.dart';

/// Plays the alarm tone from inside the app, used where the platform hands
/// the ringing over to the app once it is on screen (iOS, browser preview).
class AlarmTone {
  AudioPlayer? _player;
  AlarmSound? _sound;

  Future<void> play(AlarmSound sound) async {
    if (_player != null && _sound == sound) return;
    await stop();
    _sound = sound;
    _player = await FlameAudio.loop(sound.inAppFile, volume: 1);
  }

  Future<void> stop() async {
    final p = _player;
    _player = null;
    _sound = null;
    await p?.stop();
    await p?.dispose();
  }
}
