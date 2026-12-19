import 'dart:math' as math;

import 'package:dog_walk_alarm/game/course.dart';
import 'package:dog_walk_alarm/game/stages.dart';
import 'package:dog_walk_alarm/game/stretches.dart';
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

  test('every ready scene has three stages, the first 10 m', () {
    for (final scene in Scene.playable) {
      final stages = Stage.of(scene);
      expect(stages.map((s) => s.kind), StageKind.values);
      expect(stages.first.metres, Course.meters);
    }
    expect(Stage.of(Scene.christmasTown), isEmpty);
  });

  for (final stage in Stage.all) {
    group(stage.id, () {
      final obs = stage.build();

      test('obstacles never overlap and end before the lantern', () {
        for (var i = 1; i < obs.length; i++) {
          expect(obs[i].startX, greaterThan(obs[i - 1].endX + 100));
        }
        expect(obs.last.endX, lessThan(stage.finishX - 200));
      });

      test('every attempt lays out the same course', () {
        final again = stage.build();
        expect(
          again.map((o) => (o.startX, o.endX)),
          obs.map((o) => (o.startX, o.endX)),
        );
      });

      test('3 stars needs a faster time than 2', () {
        expect(stage.tightTime, lessThan(stage.parTime));
        expect(stage.starsFor(stage.tightTime), 3);
        expect(stage.starsFor(stage.parTime), 2);
        expect(stage.starsFor(stage.parTime + 1), 1);
      });

      test('stones and stumps can all be reached', () {
        for (final s in obs.whereType<SteppingStones>()) {
          final wet = s.water.single;
          var from = (wet.$1 - 400, wet.$1 - paw);
          for (final f in s.floors) {
            expect(bigJumpLands(from, (f.left, f.right), rise: 28), isTrue);
            from = (f.left, f.right);
          }
          expect(
            bigJumpLands(from, (wet.$2 + paw, wet.$2 + 600), rise: -28),
            isTrue,
          );
        }
        for (final s in obs.whereType<StumpHop>()) {
          final f = s.floors;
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
            );
          }
        }
      });
    });
  }

  test('easy stages have only jump-over obstacles', () {
    for (final scene in Scene.playable) {
      final easy = Stage.of(scene)[1].build();
      expect(
        easy.every(
          (o) => o is PuddleHop || o is PineconeRoll || o is DripLedge,
        ),
        isTrue,
        reason: scene.name,
      );
    }
  });

  test('every ready scene has its three stages', () {
    for (final scene in Scene.playable) {
      expect(Stage.of(scene).map((s) => s.kind), StageKind.values);
    }
  });

  test('alarm walks use the chosen scene, or a ready one for random', () {
    expect(Stage.forAlarm('pineLake').kind, StageKind.alarm);
    expect(Stage.forAlarm('harvestOrchard').scene, Scene.harvestOrchard);
    expect(Stage.forAlarm('christmasTown').scene, Scene.pineLake);
    expect(Stage.forAlarm(Stage.random).scene.ready, isTrue);
  });

  test('stretches at every level keep the drips at a walkable pace', () {
    for (var level = 0; level <= Stretches.maxLevel; level++) {
      final d = Stretches(1).build(Section.drips, 0, level) as DripLedge;
      final gapSpeed = (d.columnX(1) - d.columnX(0)) / (0.33 * d.period);
      expect(gapSpeed, lessThan(Course.walkSpeed * 1.4));
    }
  });
}
