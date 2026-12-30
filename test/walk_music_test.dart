import 'dart:async';

import 'package:dog_walk_alarm/game/walk_music.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> log;
  late WalkMusic music;

  setUp(() {
    log = [];
    music = WalkMusic(
      play: (f) async {
        log.add('load $f');
        await Future<void>.delayed(const Duration(milliseconds: 5));
        log.add('play $f');
      },
      stop: () async => log.add('stop'),
    );
  });

  test('next stage: the old walk leaving does not stop the new music', () async {
    final first = Object(), second = Object();
    await music.start(first, 'a');
    // The new walk starts, and the old one is removed while it loads.
    final started = music.start(second, 'a');
    await music.stop(first);
    await started;
    expect(log, ['load a', 'play a', 'load a', 'play a']);
    await music.stop(second);
    expect(log.last, 'stop');
  });

  test('leaving while the track loads still stops it', () async {
    final walk = Object();
    unawaited(music.start(walk, 'a'));
    await Future<void>.delayed(const Duration(milliseconds: 1));
    await music.stop(walk);
    expect(log, ['load a', 'play a', 'stop']);
  });

  test('a failed start does not block the next one', () async {
    var fail = true;
    final m = WalkMusic(
      play: (f) async => fail ? throw StateError('no sound') : log.add(f),
      stop: () async {},
    );
    await m.start(Object(), 'a');
    fail = false;
    await m.start(Object(), 'b');
    expect(log, ['b']);
  });
}
