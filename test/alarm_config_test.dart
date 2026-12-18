import 'package:dog_walk_alarm/models/alarm_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('nextOccurrence', () {
    // Thursday 17 December 2026.
    final thu0600 = DateTime(2026, 12, 17, 6, 0);

    test('one-time alarm later today rings today', () {
      const a = AlarmConfig(id: 1, hour: 6, minute: 30);
      expect(a.nextOccurrence(thu0600), DateTime(2026, 12, 17, 6, 30));
    });

    test('one-time alarm already passed rings tomorrow', () {
      const a = AlarmConfig(id: 1, hour: 5, minute: 45);
      expect(a.nextOccurrence(thu0600), DateTime(2026, 12, 18, 5, 45));
    });

    test('weekend alarm skips to Saturday', () {
      const a = AlarmConfig(id: 1, hour: 8, minute: 0, weekdays: {6, 7});
      expect(a.nextOccurrence(thu0600), DateTime(2026, 12, 19, 8, 0));
    });

    test('exactly at the alarm time moves to the next one', () {
      const a = AlarmConfig(id: 1, hour: 6, minute: 0, weekdays: {4});
      expect(a.nextOccurrence(thu0600), DateTime(2026, 12, 24, 6, 0));
    });
  });

  test('json round trip', () {
    final a = AlarmConfig(
      id: 3,
      hour: 7,
      minute: 5,
      weekdays: const {1, 3},
      snoozeMinutes: 6,
      sound: AlarmSound.bells,
      armedFor: DateTime(2026, 12, 21, 7, 5),
    );
    final b = AlarmConfig.fromJson(a.toJson());
    expect(b.toJson(), a.toJson());
  });
}
