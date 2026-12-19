import 'dart:math' as math;

import 'obstacles.dart';
import 'stages.dart';

/// The kinds of obstacle stretch. The last six each belong to the scenes
/// whose art has them (see [Scene.extras]).
enum Section {
  pinecones,
  drips,
  frogs,
  stones,
  groundhog,
  stumps,
  mushroom,
  sprinkler,
  ducks,
  seesaw,
  raft,
  hops,
}

/// Builds obstacle stretches tuned for a difficulty level, 0 (gentle) to
/// [maxLevel]. Stage layouts pick the kinds and levels; the seed only
/// varies small details such as stump sizes and stone gaps, and is fixed
/// per stage so every attempt at a stage is the same.
class Stretches {
  Stretches(int seed, [this.scene = Scene.pineLake]) : _rng = math.Random(seed);

  /// Whose art the floating tops use.
  final Scene scene;

  static const int maxLevel = 8;

  final math.Random _rng;

  double _between(double a, double b) => a + (b - a) * _rng.nextDouble();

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
      case Section.mushroom:
        return BounceMushroom(x, pond: math.min(420.0, 300 + 15 * l));
      case Section.sprinkler:
        return Sprinkler(x, period: math.max(3.2, 5.2 - 0.25 * l));
      case Section.ducks:
        final two = level >= 3;
        return DuckCrossing(
          x,
          stragglers: two ? 2 : 1,
          cycle: two ? 8.6 : math.max(6.2, 7.0 - 0.15 * l),
        );
      case Section.seesaw:
        return HaySeesaw(x, creak: math.max(0.3, 0.7 - 0.05 * l));
      case Section.raft:
        const span = 1100.0, w = 260.0;
        return FloatingHops(
          x,
          span: span,
          image: 'raft',
          tops: [
            Drifter(
              span / 2,
              width: w,
              drift: span / 2 - w / 2 - 50,
              period: math.max(5.0, 7.0 - 0.3 * l),
              phase: 0.75,
              bob: 3,
            ),
          ],
        );
      case Section.hops:
        final n = level >= 3 ? 3 : 2;
        return FloatingHops(
          x,
          span: 300 + (n - 1) * 480 + 300,
          image: scene.floater,
          tops: [
            for (var i = 0; i < n; i++)
              Drifter(
                300.0 + i * 480,
                width: 210,
                drift: 110,
                period: _between(3.6, 5.0) * (1 - 0.03 * l),
                phase: _rng.nextDouble(),
              ),
          ],
        );
    }
  }
}
