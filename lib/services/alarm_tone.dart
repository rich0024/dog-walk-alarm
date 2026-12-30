import 'dart:async';

import 'package:flame_audio/flame_audio.dart';

import '../models/alarm_config.dart';
import 'ring_log.dart';

/// One playing copy of the tone.
abstract interface class TonePlayer {
  bool get playing;
  Future<void> stop();
}

typedef TonePlayerFactory = Future<TonePlayer> Function(AlarmSound sound);

class _FlameTonePlayer implements TonePlayer {
  _FlameTonePlayer(this._p);
  final AudioPlayer _p;

  @override
  bool get playing => _p.state == PlayerState.playing;

  @override
  Future<void> stop() async {
    await _p.stop();
    await _p.dispose();
  }
}

Future<TonePlayer> _flameLoop(AlarmSound sound) async =>
    _FlameTonePlayer(await FlameAudio.loop(sound.inAppFile, volume: 1));

/// The alarm tone played from inside the app (iOS, browser preview).
///
/// The app shell is its only user: it calls [play] while an alarm rings and
/// [stop] once it is snoozed or walked off. The tone then plays until
/// [stop], whatever else happens: only one copy ever exists, and if iOS cuts
/// it (an AlarmKit alert or another app taking the audio), it is started
/// again within [keepEvery].
class AlarmTone {
  AlarmTone({TonePlayerFactory? start, this.keepEvery = const Duration(seconds: 1)})
      : _start = start ?? _flameLoop;

  final TonePlayerFactory _start;
  final Duration keepEvery;

  /// What should be playing; null when silent.
  AlarmSound? _want;
  TonePlayer? _player;
  bool _starting = false;
  Timer? _keeper;

  bool get wanted => _want != null;
  bool get playing => _player?.playing ?? false;

  Future<void> play(AlarmSound sound) async {
    if (_want == sound) return;
    if (_want != null) await _drop();
    _want = sound;
    RingLog.add('tone on (${sound.name})');
    _keeper ??= Timer.periodic(keepEvery, (_) => _keep());
    await _keep();
  }

  Future<void> stop() async {
    _keeper?.cancel();
    _keeper = null;
    if (_want != null) RingLog.add('tone off');
    _want = null;
    await _drop();
  }

  Future<void> _drop() async {
    final p = _player;
    _player = null;
    await p?.stop();
  }

  /// Make what plays match [_want].
  Future<void> _keep() async {
    final want = _want;
    if (want == null || _starting) return;
    final p = _player;
    if (p != null && p.playing) return;
    if (p != null) {
      RingLog.add('tone was cut, restarting');
      _player = null;
      await p.stop();
    }
    _starting = true;
    try {
      final fresh = await _start(want);
      if (_want != want) {
        await fresh.stop(); // stopped or changed while starting
      } else {
        _player = fresh;
      }
    } catch (e) {
      RingLog.add('tone failed to start: $e');
    } finally {
      _starting = false;
    }
  }
}
