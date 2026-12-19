import 'dart:math' as math;

import 'course.dart';
import 'obstacles.dart';

/// The kinds of stretch that come after the first 10 m.
enum Section { pinecones, drips, frogs, stones, groundhog, stumps }

/// Lays out the endless walk past the 10 m lantern, one stretch at a time,
/// getting a little harder every [Endless.metresPerLevel].
class EndlessCourse {
  EndlessCourse(int seed) : _rng = math.Random(seed);

  final math.Random _rng;
  double _nextX = Course.finishX + 620;
  final _bag = <Section>[];
  Section? _last;
  bool _firstBag = true;

  /// Where the next stretch will start.
  double get nextX => _nextX;

  /// Difficulty at world [x]: 0 at the lantern, one more every
  /// [Endless.metresPerLevel].
  static int levelAt(double x) {
    final m = (x - Course.startX) / Course.ppm - Course.meters;
    return (m / Endless.metresPerLevel).floor().clamp(0, Endless.maxLevel);
  }

  Section _pick() {
    if (_bag.isEmpty) {
      // The first round introduces each kind once, easiest first.
      _bag.addAll(
        _firstBag
            ? const [
                Section.pinecones,
                Section.drips,
                Section.frogs,
                Section.stones,
                Section.groundhog,
                Section.stumps,
              ]
            : (Section.values.toList()..shuffle(_rng)),
      );
      if (!_firstBag && _bag.first == _last) _bag.add(_bag.removeAt(0));
      _firstBag = false;
    }
    return _last = _bag.removeAt(0);
  }

  double _between(double a, double b) => a + (b - a) * _rng.nextDouble();

  /// The next obstacles: sometimes a puddle in the gap, then a stretch.
  List<Obstacle> next() {
    final out = <Obstacle>[];
    final level = levelAt(_nextX);
    if (level >= 1 && _rng.nextDouble() < 0.4) {
      final size = _rng.nextBool() ? PuddleSize.small : PuddleSize.medium;
      final c = _nextX + 420;
      out.add(PuddleHop(size, c));
      _nextX = c + size.width / 2 + 420;
    }
    final o = build(_pick(), _nextX, level);
    out.add(o);
    _nextX = o.endX + _between(Endless.gapMin, Endless.gapMax);
    return out;
  }

  /// One stretch of [kind] starting at [x], tuned for [level].
  Obstacle build(Section kind, double x, int level) {
    final l = level.toDouble();
    switch (kind) {
      case Section.drips:
        return DripLedge(
          x,
          columns: math.min(4, 2 + (level >= 2 ? 1 : 0) + (level >= 4 ? 1 : 0)),
          period: math.max(1.5, 2.6 - 0.15 * l),
        );
      case Section.groundhog:
        return GroundhogWatch(
          x,
          rng: _rng,
          awayTime: math.max(1.4, 3.2 - 0.25 * l),
          warnTime: math.max(0.35, 0.8 - 0.06 * l),
        );
      case Section.pinecones:
        return PineconeRoll(
          x,
          length: math.min(2200.0, 1300 + 150 * l),
          speed: math.min(420.0, 260 + 20 * l),
          interval: math.max(1.5, 2.5 - 0.1 * l),
        );
      case Section.frogs:
        return FrogHop(
          x,
          count: level >= 3 ? 2 : 1,
          sitTime: math.max(0.6, 1.2 - 0.08 * l),
        );
      case Section.stones:
        final n = 2 + (level >= 2 ? 1 : 0) + (level >= 4 ? 1 : 0);
        final lo = math.min(440.0, 380 + 10 * l),
            hi = math.min(600.0, 480 + 15 * l);
        return SteppingStones(
          x,
          gaps: [for (var i = 0; i <= n; i++) _between(lo, hi)],
          stoneTop: math.max(100.0, 150 - 8 * l),
        );
      case Section.stumps:
        final n = level >= 3 ? 4 : 3;
        final sizes = <StumpSize>[];
        for (var i = 0; i < n; i++) {
          var s = StumpSize.values[_rng.nextInt(3)];
          // Start low, and never stack two of the same in a row.
          if (i == 0) s = StumpSize.short;
          if (i > 0 && s == sizes.last) {
            s = StumpSize.values[(s.index + 1) % 3];
          }
          sizes.add(s);
        }
        final lo = math.min(380.0, 280 + 12 * l),
            hi = math.min(460.0, 360 + 12 * l);
        return StumpHop(
          x,
          stumps: sizes,
          gaps: [for (var i = 1; i < n; i++) _between(lo, hi)],
        );
    }
  }
}

/// Tuning for the endless walk.
abstract final class Endless {
  /// Metres between difficulty steps.
  static const double metresPerLevel = 25;
  static const int maxLevel = 8;

  /// Flat path between stretches, in world pixels.
  static const double gapMin = 700;
  static const double gapMax = 1000;

  /// A marker post every this many metres after the lantern.
  static const int markerEvery = 5;
}
