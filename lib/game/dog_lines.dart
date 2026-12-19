import 'dart:math' as math;

import 'breeds.dart';

/// Cozy things the dog "says" when the alarm rings and after the walk.
abstract final class DogLines {
  static final _rng = math.Random();

  static String _pick(List<String> lines, [int? seed]) =>
      lines[(seed ?? _rng.nextInt(1 << 30)) % lines.length];

  /// Shown on the ringing screen. A new one each time it opens.
  static String morning() {
    final n = Breed.called(capital: true);
    return _pick([
      '$n is wagging by the door.',
      '$n has the leash ready!',
      '$n thinks it\'s a lovely morning for a walk.',
      'Rise and shine! $n is waiting.',
      '$n did a big stretch. Your turn!',
      '$n brought you a sock. Walk time?',
    ]);
  }

  /// Shown under "Good morning!" after the alarm walk. The same [seed]
  /// gives the same line, so it holds still while the panel rebuilds.
  static String thanks({int? seed}) {
    final n = Breed.called(capital: true);
    return _pick([
      '$n says thank you for the walk!',
      '$n is one happy pup.',
      '$n loved that. Have a great day!',
      'Tail wags all round from $n.',
    ], seed);
  }
}
