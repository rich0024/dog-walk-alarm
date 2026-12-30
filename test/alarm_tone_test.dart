import 'package:dog_walk_alarm/models/alarm_config.dart';
import 'package:dog_walk_alarm/services/alarm_tone.dart';
import 'package:flutter_test/flutter_test.dart';

class FakePlayer implements TonePlayer {
  @override
  bool playing = true;
  bool stopped = false;

  @override
  Future<void> stop() async {
    playing = false;
    stopped = true;
  }
}

void main() {
  late List<FakePlayer> started;
  late AlarmTone tone;

  Future<TonePlayer> start(AlarmSound _) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final p = FakePlayer();
    started.add(p);
    return p;
  }

  int live() => started.where((p) => p.playing).length;

  setUp(() {
    started = [];
    tone = AlarmTone(start: start, keepEvery: const Duration(milliseconds: 20));
  });
  tearDown(() => tone.stop());

  test('playing on every rebuild keeps exactly one copy', () async {
    await Future.wait([
      for (var i = 0; i < 5; i++) tone.play(AlarmSound.gentle),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(live(), 1);
  });

  test('a tone cut by iOS starts again', () async {
    await tone.play(AlarmSound.gentle);
    started.single.playing = false; // an AlarmKit alert took the audio
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(live(), 1);
    expect(started.length, 2);
  });

  test('stop silences it for good, even while starting', () async {
    final starting = tone.play(AlarmSound.gentle);
    await tone.stop();
    await starting;
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(live(), 0);
  });

  test('after stop, a cut tone is not restarted', () async {
    await tone.play(AlarmSound.gentle);
    await tone.stop();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(live(), 0);
    expect(started.length, 1);
  });
}
