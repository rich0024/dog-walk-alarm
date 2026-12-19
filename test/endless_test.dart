import 'dart:math' as math;

import 'package:dog_walk_alarm/game/course.dart';
import 'package:dog_walk_alarm/game/endless.dart';
import 'package:dog_walk_alarm/game/obstacles.dart';
import 'package:flutter_test/flutter_test.dart';

/// Horizontal distance of a jump that lands [rise] px higher than it took
/// off (negative: lower).
double reach(double up, double forward, {double rise = 0}) {
  const g = Course.gravity;
  // -up*t + g*t^2/2 = -rise, the later root.
  final disc = up * up - 2 * g * rise;
  final t = (up + math.sqrt(math.max(0.0, disc))) / g;
  return forward * t;
}

double bigReach(double p, {double rise = 0}) => reach(
  Course.bigJumpUpMin + Course.bigJumpUpExtra * p,
  Course.bigJumpForwardMin + Course.bigJumpForwardExtra * p,
  rise: rise,
);

/// Whether some big jump taken from anywhere in [from] lands inside [to].
bool bigJumpLands(
  (double, double) from,
  (double, double) to, {
  double rise = 0,
}) {
  final near = bigReach(0.2, rise: rise), far = bigReach(1, rise: rise);
  return from.$1 + near <= to.$2 && from.$2 + far >= to.$1;
}

/// Whether a small or a big jump from somewhere in [from] lands in [to].
bool someJumpLands(
  (double, double) from,
  (double, double) to, {
  double rise = 0,
}) {
  final small = reach(Course.smallJumpUp, Course.smallJumpForward, rise: rise);
  return bigJumpLands(from, to, rise: rise) ||
      (from.$1 + small <= to.$2 && from.$2 + small >= to.$1);
}

void main() {
  const paw = Course.pawHalfWidth;

  test('every stone and the far bank can be reached with a big jump', () {
    for (var seed = 0; seed < 40; seed++) {
      final course = EndlessCourse(seed);
      for (var level = 0; level <= Endless.maxLevel; level++) {
        final s = course.build(Section.stones, 0, level) as SteppingStones;
        // Standing spots: the near bank up to the water, each stone, and
        // the far bank.
        final wet = s.water.single;
        var from = (wet.$1 - 400, wet.$1 - paw);
        for (final f in s.floors) {
          expect(
            bigJumpLands(from, (f.left, f.right), rise: 28),
            isTrue,
            reason: 'seed $seed level $level',
          );
          from = (f.left, f.right);
        }
        expect(
          bigJumpLands(from, (wet.$2 + paw, wet.$2 + 600), rise: -28),
          isTrue,
        );
      }
    }
  });

  test('a small jump is too short for the stones', () {
    final small = reach(Course.smallJumpUp, Course.smallJumpForward, rise: 28);
    for (var level = 0; level <= Endless.maxLevel; level++) {
      final s =
          EndlessCourse(1).build(Section.stones, 0, level) as SteppingStones;
      final first = s.floors.first;
      final bank = s.water.single.$1 - paw;
      expect(bank + small, lessThan(first.left + 10));
    }
  });

  test('each stump can be reached from the one before', () {
    for (var seed = 0; seed < 40; seed++) {
      final course = EndlessCourse(seed);
      for (var level = 0; level <= Endless.maxLevel; level++) {
        final s = course.build(Section.stumps, 0, level) as StumpHop;
        final f = s.floors;
        // Up onto the first stump from the dry ground before it.
        expect(
          someJumpLands(
            (f.first.left - 500, f.first.left - paw),
            (f.first.left, f.first.right),
            rise: Course.groundY - f.first.top,
          ),
          isTrue,
        );
        for (var i = 1; i < f.length; i++) {
          expect(
            someJumpLands(
              (f[i - 1].left, f[i - 1].right),
              (f[i].left, f[i].right),
              rise: f[i - 1].top - f[i].top,
            ),
            isTrue,
            reason:
                'seed $seed level $level stump $i '
                '${f[i - 1].left}-${f[i - 1].right}@${f[i - 1].top} -> '
                '${f[i].left}-${f[i].right}@${f[i].top} '
                'near ${bigReach(0.2, rise: f[i - 1].top - f[i].top)} far ${bigReach(1, rise: f[i - 1].top - f[i].top)}',
          );
        }
      }
    }
  });

  test('the drips leave a dry gap that travels at about walking pace', () {
    for (var level = 0; level <= Endless.maxLevel; level++) {
      final d = EndlessCourse(1).build(Section.drips, 0, level) as DripLedge;
      final spacing = d.columnX(1) - d.columnX(0);
      final gapSpeed = spacing / (0.33 * d.period);
      expect(
        gapSpeed,
        lessThan(Course.walkSpeed * 1.4),
        reason: 'level $level',
      );
      expect((1 - DripLedge.onShare) * d.period, greaterThan(0.8));
    }
  });

  test('levels rise every 25 m past the lantern and stop at the top', () {
    double at(double m) => Course.startX + m * Course.ppm;
    expect(EndlessCourse.levelAt(at(12)), 0);
    expect(EndlessCourse.levelAt(at(36)), 1);
    expect(EndlessCourse.levelAt(at(1000)), Endless.maxLevel);
  });

  test('stretches never overlap and the first round has one of each', () {
    final course = EndlessCourse(7);
    final all = <Obstacle>[];
    while (all.whereType<StumpHop>().isEmpty) {
      all.addAll(course.next());
    }
    for (var i = 1; i < all.length; i++) {
      expect(all[i].startX, greaterThan(all[i - 1].endX));
    }
    expect(all.whereType<PineconeRoll>(), hasLength(1));
    expect(all.whereType<DripLedge>(), hasLength(1));
    expect(all.whereType<FrogHop>(), hasLength(1));
    expect(all.whereType<SteppingStones>(), hasLength(1));
    expect(all.whereType<GroundhogWatch>(), hasLength(1));
  });
}
