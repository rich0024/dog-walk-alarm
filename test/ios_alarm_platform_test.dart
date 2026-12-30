import 'dart:async';

import 'package:dog_walk_alarm/models/alarm_config.dart';
import 'package:dog_walk_alarm/services/alarm_platform.dart';
import 'package:flutter_alarmkit/flutter_alarmkit.dart' as kit;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AlarmKit stand-in: tracks which alarms are live.
class FakeKit implements kit.FlutterAlarmkit {
  final live = <String, kit.AlarmState>{};
  var _n = 0;

  /// Makes scheduling slow, to catch renewals racing a disarm.
  Completer<void>? gate;

  Future<String> _add() async {
    final id = 'a${_n++}';
    final g = gate;
    if (g != null) await g.future;
    live[id] = kit.AlarmState.scheduled;
    return id;
  }

  @override
  Future<String> scheduleOneShotAlarm({
    required double timestamp,
    String? label,
    String? tintColor,
    String? soundPath,
    kit.AlarmUIConfig? uiConfig,
    kit.AlarmMetadata? metadata,
    int? snoozeSeconds,
    kit.AlarmButtonConfig? openAppButton,
    bool noPause = false,
  }) =>
      _add();

  @override
  Future<String> setCountdownAlarm({
    required int countdownDurationInSeconds,
    required int repeatDurationInSeconds,
    String? label,
    String? tintColor,
    String? soundPath,
    kit.AlarmUIConfig? uiConfig,
    kit.AlarmMetadata? metadata,
    kit.AlarmButtonConfig? openAppButton,
    bool noPause = false,
  }) =>
      _add();

  @override
  Future<List<kit.Alarm>> getAlarms() async => [
        for (final e in live.entries) kit.Alarm(id: e.key, state: e.value),
      ];

  @override
  Future<bool> stopAlarm({required String alarmId}) async =>
      live.remove(alarmId) != null;

  @override
  Future<bool> cancelAlarm({required String alarmId}) async =>
      live.remove(alarmId) != null;

  @override
  Stream<kit.AlarmUpdateEvent> alarmUpdates() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// In-memory stand-in for the async preferences API.
class FakePrefs implements SharedPreferencesAsync {
  final values = <String, String>{};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeKit alarmkit;
  late FakePrefs prefs;
  late IosAlarmPlatform platform;
  const alarm = AlarmConfig(id: 1, hour: 6, minute: 30);
  final at = DateTime.now().add(const Duration(minutes: 1));

  setUp(() async {
    alarmkit = FakeKit();
    prefs = FakePrefs();
    platform = IosAlarmPlatform(prefs, alarmkit);
    await platform.init();
  });

  tearDown(() => platform.disarm(alarm.id));

  test('arming schedules the first ring and every follow-up', () async {
    await platform.arm(alarm, at);
    expect(alarmkit.live.length,
        1 + IosAlarmPlatform.followUpOffsets.length);
  });

  test('finishing the walk cancels every ring and the guard', () async {
    await platform.arm(alarm, at);
    await platform.handOverToApp(alarm.id);
    await platform.disarm(alarm.id);
    expect(alarmkit.live, isEmpty);
  });

  test('a snoozed ring is cancelled too', () async {
    await platform.arm(alarm, at, snoozesLeft: 1);
    await platform.disarm(alarm.id);
    expect(alarmkit.live, isEmpty);
  });

  test('a guard renewal racing the disarm leaves nothing behind', () async {
    await platform.arm(alarm, at);
    await platform.handOverToApp(alarm.id);
    alarmkit.gate = Completer<void>();
    // A renewal is now waiting on AlarmKit when the walk is finished.
    await Future<void>.delayed(IosAlarmPlatform.guardEvery * 1.2);
    final done = platform.disarm(alarm.id);
    alarmkit.gate!.complete();
    alarmkit.gate = null;
    await done;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(alarmkit.live, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('handing over after the disarm does not start a guard', () async {
    await platform.arm(alarm, at);
    final disarm = platform.disarm(alarm.id);
    final late = platform.handOverToApp(alarm.id);
    await disarm;
    await late;
    expect(alarmkit.live, isEmpty);
  });

  test('a restart sweeps rings left from a finished alarm', () async {
    await platform.arm(alarm, at);
    // The app is killed mid-walk; a stray ring nobody knows about exists.
    alarmkit.live['stray'] = kit.AlarmState.scheduled;
    final restarted = IosAlarmPlatform(prefs, alarmkit);
    await restarted.init();
    await restarted.sweep({}); // the alarm is no longer armed
    expect(alarmkit.live, isEmpty);
  });

  test('the sweep keeps rings of alarms still armed', () async {
    await platform.arm(alarm, at);
    alarmkit.live['stray'] = kit.AlarmState.scheduled;
    await platform.sweep({alarm.id});
    expect(alarmkit.live.containsKey('stray'), isFalse);
    expect(alarmkit.live.length,
        1 + IosAlarmPlatform.followUpOffsets.length);
  });
}
