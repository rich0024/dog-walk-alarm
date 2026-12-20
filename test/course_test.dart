import 'package:dog_walk_alarm/game/course.dart';
import 'package:flutter_test/flutter_test.dart';

double jumpDistance(double up, double forward) =>
    forward * 2 * up / Course.gravity;

double needed(PuddleSize p) =>
    p.width * Course.wetShare + 2 * Course.pawHalfWidth;

void main() {
  test('a small jump clears small and medium puddles', () {
    final d = jumpDistance(Course.smallJumpUp, Course.smallJumpForward);
    expect(d, greaterThan(needed(PuddleSize.small) + 100));
    expect(d, greaterThan(needed(PuddleSize.medium) + 30));
    expect(d, lessThan(needed(PuddleSize.large)));
  });

  test('even the weakest big jump clears a large puddle', () {
    const p = Course.superMinPower;
    final d = jumpDistance(
      Course.bigJumpUpMin + Course.bigJumpUpExtra * p,
      Course.bigJumpForwardMin + Course.bigJumpForwardExtra * p,
    );
    expect(d, greaterThan(needed(PuddleSize.large)));
  });

  test('puddles leave dry ground to land on between them', () {
    final list = Course.puddles;
    for (var i = 1; i < list.length; i++) {
      final (m0, a) = list[i - 1];
      final (m1, b) = list[i];
      final gap = (m1 - m0) * Course.ppm - a.width / 2 - b.width / 2;
      expect(gap, greaterThan(100), reason: 'between puddle ${i - 1} and $i');
    }
    expect(
      list.last.$1 * Course.ppm + list.last.$2.width / 2,
      lessThan(Course.meters * Course.ppm - 100),
    );
  });

  test('super jump charge climbs slowly, waits at full, then starts over', () {
    expect(Course.superPower(0), Course.superMinPower);
    expect(Course.superPower(Course.superChargeTime / 2), closeTo(0.6, 1e-9));
    expect(Course.superPower(Course.superChargeTime), 1);
    expect(
      Course.superPower(Course.superChargeTime + Course.superHoldAtMax - 0.01),
      1,
    );
    expect(
      Course.superPower(Course.superChargeTime + Course.superHoldAtMax + 0.01),
      lessThan(0.3),
    );
  });
}
