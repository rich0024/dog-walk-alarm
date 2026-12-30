import 'package:dog_walk_alarm/models/alarm_config.dart';
import 'package:dog_walk_alarm/services/alarm_controller.dart';
import 'package:dog_walk_alarm/services/alarm_platform.dart';
import 'package:dog_walk_alarm/services/alarm_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late PreviewAlarmPlatform platform;
  late MemoryAlarmStore store;
  late AlarmController c;

  setUp(() async {
    now = DateTime(2026, 12, 17, 6, 0); // Thursday
    platform = PreviewAlarmPlatform();
    store = MemoryAlarmStore();
    c = AlarmController(store: store, platform: platform, clock: () => now);
    await c.load();
  });

  test('adding an alarm arms it for its next time', () async {
    final a = await c.addAlarm(hour: 6, minute: 30);
    expect(platform.armed[a.id], DateTime(2026, 12, 17, 6, 30));
    expect(c.nextRing, DateTime(2026, 12, 17, 6, 30));
    expect(c.phase, RingPhase.idle);
  });

  test('rings at its time, snoozes twice, then must be walked off', () async {
    final a = await c.addAlarm(hour: 6, minute: 30, snoozeMinutes: 8);
    now = DateTime(2026, 12, 17, 6, 30, 3);
    await c.refresh();
    expect(c.phase, RingPhase.ringing);
    expect(c.session!.snoozesLeft, 2);

    await c.snooze();
    expect(c.phase, RingPhase.snoozed);
    expect(c.session!.ringAt, DateTime(2026, 12, 17, 6, 38, 3));
    expect(platform.armed[a.id], DateTime(2026, 12, 17, 6, 38, 3));

    now = DateTime(2026, 12, 17, 6, 38, 4);
    await c.refresh();
    expect(c.phase, RingPhase.ringing);
    await c.snooze();
    now = DateTime(2026, 12, 17, 6, 47);
    await c.refresh();
    expect(c.phase, RingPhase.ringing);
    expect(c.canSnooze, isFalse);
    await c.snooze(); // No effect.
    expect(c.phase, RingPhase.ringing);

    await c.completeWalk();
    expect(c.phase, RingPhase.idle);
    // One-time alarm switches itself off.
    expect(c.alarms.single.enabled, isFalse);
    expect(platform.armed.containsKey(a.id), isFalse);
  });

  test('a repeating alarm re-arms for its next day after the walk', () async {
    final a = await c.addAlarm(hour: 6, minute: 30, weekdays: {1, 2, 3, 4, 5});
    now = DateTime(2026, 12, 17, 6, 30, 1);
    await c.refresh();
    await c.completeWalk();
    expect(c.alarms.single.enabled, isTrue);
    expect(platform.armed[a.id], DateTime(2026, 12, 18, 6, 30));
  });

  test("I'm up ends the snooze early", () async {
    await c.addAlarm(hour: 6, minute: 30);
    now = DateTime(2026, 12, 17, 6, 30, 1);
    await c.refresh();
    await c.snooze();
    now = DateTime(2026, 12, 17, 6, 32);
    await c.wakeUpEarly();
    expect(c.phase, RingPhase.ringing);
  });

  test('a ringing alarm cannot be deleted', () async {
    final a = await c.addAlarm(hour: 6, minute: 30);
    now = DateTime(2026, 12, 17, 6, 31);
    await c.refresh();
    expect(await c.deleteAlarm(a), isFalse);
    expect(c.alarms, hasLength(1));
  });

  test('a ring nobody answered for hours is dropped', () async {
    final a = await c.addAlarm(hour: 6, minute: 30, weekdays: {4, 5});
    now = DateTime(2026, 12, 17, 6, 31);
    await c.refresh();
    expect(c.phase, RingPhase.ringing);
    now = DateTime(2026, 12, 17, 9, 0);
    await c.refresh();
    expect(c.phase, RingPhase.idle);
    expect(platform.armed[a.id], DateTime(2026, 12, 18, 6, 30));
  });

  test('state survives a restart', () async {
    await c.addAlarm(hour: 6, minute: 30);
    now = DateTime(2026, 12, 17, 6, 30, 1);
    await c.refresh();
    await c.snooze();

    final again =
        AlarmController(store: store, platform: platform, clock: () => now);
    await again.load();
    expect(again.phase, RingPhase.snoozed);
    expect(again.session!.snoozesUsed, 1);
    expect(again.alarms.single.sound, AlarmSound.gentle);
  });

  test('a clock check during the walk-off does not restart the ring', () async {
    await c.addAlarm(hour: 6, minute: 30);
    now = DateTime(2026, 12, 17, 6, 31);
    await c.refresh();
    expect(c.phase, RingPhase.ringing);
    // The app re-checks the clock every few seconds, so one can land while
    // the walk is being completed.
    await Future.wait([c.completeWalk(), c.refresh(), c.refresh()]);
    expect(c.phase, RingPhase.idle);
    expect(c.session, isNull);
  });

  test('a failed tidy-up blocks neither opening the app nor the win', () async {
    final c = AlarmController(
      store: MemoryAlarmStore(),
      platform: _NoSweep(),
      clock: () => now,
    );
    await c.load();
    await c.addAlarm(hour: 6, minute: 30);
    now = DateTime(2026, 12, 17, 6, 30, 1);
    await c.refresh();
    await c.completeWalk();
    expect(c.phase, RingPhase.idle);
    expect(c.alarms.single.enabled, isFalse);
  });
}

class _NoSweep extends PreviewAlarmPlatform {
  @override
  Future<void> sweep(Set<int> keep) async => throw StateError('refused');
}
