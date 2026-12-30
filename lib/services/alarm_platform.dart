import 'dart:async';
import 'dart:convert';

import 'package:alarm/alarm.dart' as android_alarm;
import 'package:flutter/foundation.dart';
import 'package:flutter_alarmkit/flutter_alarmkit.dart' as kit;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/breeds.dart';
import '../game/stages.dart';
import '../models/alarm_config.dart';

/// The part of alarm handling that differs per platform: making the phone
/// ring at a given time, even when the app is closed.
///
/// The app itself decides *whether* an alarm is ringing from the times it
/// stored (see AlarmController). The platform only makes noise and tells the
/// app when something changed.
abstract interface class AlarmPlatform {
  Future<void> init();

  /// Ask for the permissions alarms need. Returns false if refused.
  Future<bool> requestPermissions();

  /// Ring [alarm] at [at], replacing anything already armed for it.
  /// [snoozesLeft] is how many snoozes the ring still allows, for platforms
  /// whose own alarm screen offers them (iOS).
  Future<void> arm(AlarmConfig alarm, DateTime at, {int snoozesLeft});

  /// Snoozes taken outside the app (iOS lock screen) for [alarmId]'s ring
  /// that started at [firstRangAt], as of [now].
  int snoozesTakenOutside(int alarmId, DateTime now);

  /// Cancel [alarmId] and stop it if it is ringing now.
  Future<void> disarm(int alarmId);

  /// The app is on screen showing the ringing alarm. On iOS this stops the
  /// system alert, and the app plays the tone itself.
  Future<void> handOverToApp(int alarmId);

  /// The app stopped showing the ringing alarm (closed, left, or a different
  /// screen). On iOS the guard alarm is left to ring.
  Future<void> appLeft();

  /// Whether the app should play the alarm tone itself while it is open.
  bool get appPlaysTone;

  /// Fires when an alarm starts or stops ringing at the platform level.
  Stream<void> get changes;
}

AlarmPlatform createPlatformAlarms() {
  if (kIsWeb) return PreviewAlarmPlatform();
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => AndroidAlarmPlatform(),
    TargetPlatform.iOS => IosAlarmPlatform(),
    _ => PreviewAlarmPlatform(),
  };
}

/// Android: the `alarm` plugin. It arms AlarmManager.setAlarmClock, rings
/// from a foreground service, and opens the app over the lock screen with a
/// full-screen intent. The notification has no Stop button and swiping it
/// away does not stop the ringing, so the walk is the only way out.
class AndroidAlarmPlatform implements AlarmPlatform {
  @override
  Future<void> init() => android_alarm.Alarm.init();

  @override
  Future<bool> requestPermissions() async {
    final notifications = await Permission.notification.request();
    var exact = await Permission.scheduleExactAlarm.status;
    if (!exact.isGranted) exact = await Permission.scheduleExactAlarm.request();
    return notifications.isGranted && exact.isGranted;
  }

  @override
  Future<void> arm(AlarmConfig alarm, DateTime at,
      {int snoozesLeft = maxSnoozes}) async {
    await android_alarm.Alarm.set(
      alarmSettings: android_alarm.AlarmSettings(
        id: alarm.id,
        dateTime: at,
        assetAudioPath: alarm.sound.androidAsset,
        loopAudio: true,
        vibrate: true,
        androidFullScreenIntent: true,
        androidStopAlarmOnTermination: false,
        warningNotificationOnKill: false,
        volumeSettings: android_alarm.VolumeSettings.fade(
          fadeDuration: Duration(seconds: 15),
          volume: 0.9,
          volumeEnforced: true,
        ),
        notificationSettings: android_alarm.NotificationSettings(
          title: 'Time for a walk!',
          body: 'Walk ${Breed.called()} '
              '${WalkLength.byName(alarm.walkLength).metres.toInt()} m '
              'to turn off the alarm.',
          androidStopAlarmOnDismiss: false,
        ),
      ),
    );
  }

  @override
  int snoozesTakenOutside(int alarmId, DateTime now) => 0;

  @override
  Future<void> disarm(int alarmId) => android_alarm.Alarm.stop(alarmId);

  @override
  Future<void> handOverToApp(int alarmId) async {}

  @override
  Future<void> appLeft() async {}

  @override
  bool get appPlaysTone => false;

  @override
  Stream<void> get changes => android_alarm.Alarm.ringing.map((_) {});
}

/// iOS 26+: AlarmKit, which rings through Do Not Disturb and when the app
/// was closed. iOS draws the ringing screen itself (title, tint, buttons, no
/// pictures), so the dog shows in the Live Activity while snoozed.
///
/// Each alarm is armed as a chain:
///
/// * the first ring has a Snooze button while snoozes are left. Snoozing
///   counts down `snoozeMinutes` on the lock screen (with the dog) and rings
///   again;
/// * once the snoozes are used up, [followUps] rings every [followUpGap]
///   follow whatever the lock screen does. Only the walk (which cancels the
///   chain) stops them for good.
///
/// While the app is open on the ringing screen it plays the tone itself and
/// keeps a guard alarm [guardLead] ahead, renewed every [guardEvery]. If the
/// app is swiped away or left mid-ring, the guard rings within seconds.
class IosAlarmPlatform implements AlarmPlatform {
  IosAlarmPlatform([SharedPreferencesAsync? prefs])
      : _prefs = prefs ?? SharedPreferencesAsync();

  static const followUps = 15;
  static const followUpGap = Duration(minutes: 2);
  static const guardLead = Duration(seconds: 20);
  static const guardEvery = Duration(seconds: 5);
  static const _key = 'alarmkit.chains.v2';
  static const _legacyKey = 'alarmkit.ids.v1';

  final SharedPreferencesAsync _prefs;
  final _kit = kit.FlutterAlarmkit();

  /// App alarm id -> the chain armed for it.
  Map<int, _Chain> _chains = {};

  Timer? _guardTimer;
  int? _guardFor;
  String? _guardId;

  @override
  Future<void> init() async {
    final raw = await _prefs.getString(_key);
    if (raw != null) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _chains = {
        for (final e in map.entries)
          int.parse(e.key): _Chain.fromJson(e.value as Map<String, dynamic>),
      };
    }
    // Chains armed by the previous version keep ringing as they were; keep
    // their ids so they are cancelled when the alarm is next armed or walked.
    final legacy = await _prefs.getString(_legacyKey);
    if (legacy != null) {
      final map = jsonDecode(legacy) as Map<String, dynamic>;
      for (final e in map.entries) {
        _chains.putIfAbsent(
          int.parse(e.key),
          () => _Chain(
            ids: (e.value as List).cast<String>(),
            times: const [],
            snoozeRings: 0,
            snoozesBefore: 0,
            sound: '',
          ),
        );
      }
      await _save();
      await _prefs.remove(_legacyKey);
    }
  }

  Future<void> _save() => _prefs.setString(_key,
      jsonEncode({for (final e in _chains.entries) '${e.key}': e.value.toJson()}));

  @override
  Future<bool> requestPermissions() => _kit.requestAuthorization();

  @override
  Future<void> arm(AlarmConfig alarm, DateTime at,
      {int snoozesLeft = maxSnoozes}) async {
    await _cancel(alarm.id);
    final dog = Breed.called();
    final snooze = Duration(minutes: alarm.snoozeMinutes);
    final picture = kit.AlarmMetadata(
      icon: 'asset:widget_dog_${Breed.current.value.name.toLowerCase()}',
      subtitle: '${Breed.called(capital: true)} is waiting for a walk',
    );
    final ids = <String>[];
    final times = <DateTime>[];
    Future<void> ring(DateTime t, String label, {int snoozeSeconds = 0}) async {
      ids.add(await _kit.scheduleOneShotAlarm(
        timestamp: t.millisecondsSinceEpoch.toDouble(),
        label: label,
        tintColor: '#D9824F',
        soundPath: alarm.sound.iosAsset,
        metadata: picture,
        snoozeSeconds: snoozeSeconds,
        uiConfig: const kit.AlarmUIConfig(
          repeatButton: kit.AlarmButtonConfig(text: 'Snooze', icon: 'zzz'),
          countdownTitle: 'Snoozing',
        ),
      ));
      times.add(t);
    }

    await ring(
      at,
      snoozesLeft > 0 ? 'Walk $dog! ($snoozesLeft snoozes left)' : 'Walk $dog!',
      snoozeSeconds: snoozesLeft > 0 ? snooze.inSeconds : 0,
    );
    // Follow-ups start once every snooze would have run out, half a minute
    // after the last snoozed ring so the two don't overlap.
    final from = snoozesLeft > 0
        ? at.add(snooze * snoozesLeft + const Duration(seconds: 30))
        : at;
    for (var i = snoozesLeft > 0 ? 0 : 1; i <= followUps; i++) {
      await ring(from.add(followUpGap * i), 'No snoozes left. Walk $dog!');
    }
    _chains[alarm.id] = _Chain(
      ids: ids,
      times: times,
      snoozeRings: snoozesLeft,
      snoozesBefore: maxSnoozes - snoozesLeft,
      sound: alarm.sound.iosAsset,
      snoozeMinutes: alarm.snoozeMinutes,
    );
    await _save();
  }

  @override
  int snoozesTakenOutside(int alarmId, DateTime now) {
    final c = _chains[alarmId];
    if (c == null || c.times.isEmpty || c.snoozeMinutes == 0) return 0;
    // Each snooze on the lock screen lasts snoozeMinutes, so the time since
    // the first ring says how many could have been used.
    final passed = now.difference(c.times.first).inSeconds ~/
        (c.snoozeMinutes * 60);
    return c.snoozesBefore + passed.clamp(0, c.snoozeRings);
  }

  Future<void> _kill(String id) async {
    try {
      await _kit.stopAlarm(alarmId: id);
    } catch (_) {}
    try {
      await _kit.cancelAlarm(alarmId: id);
    } catch (_) {
      // Already gone; nothing to cancel.
    }
  }

  Future<void> _cancel(int alarmId) async {
    final c = _chains.remove(alarmId);
    for (final id in c?.ids ?? const <String>[]) {
      await _kill(id);
    }
  }

  @override
  Future<void> disarm(int alarmId) async {
    if (_guardFor == alarmId) await _stopGuard();
    await _cancel(alarmId);
    await _save();
  }

  @override
  Future<void> handOverToApp(int alarmId) async {
    final mine = {...?_chains[alarmId]?.ids, ?_guardId};
    for (final a in await _kit.getAlarms()) {
      if (mine.contains(a.id) && a.state == kit.AlarmState.alerting) {
        await _kit.stopAlarm(alarmId: a.id);
      }
    }
    if (_guardFor != alarmId) {
      await _stopGuard();
      _guardFor = alarmId;
      await _renewGuard();
      _guardTimer = Timer.periodic(guardEvery, (_) => _renewGuard());
    }
  }

  @override
  Future<void> appLeft() async {
    // Stop pushing the guard forward so it rings, but keep it armed.
    _guardTimer?.cancel();
    _guardTimer = null;
    _guardFor = null;
  }

  bool _renewing = false;

  Future<void> _renewGuard() async {
    final alarmId = _guardFor;
    if (alarmId == null || _renewing) return;
    _renewing = true;
    try {
      final old = _guardId;
      _guardId = await _kit.scheduleOneShotAlarm(
        timestamp:
            DateTime.now().add(guardLead).millisecondsSinceEpoch.toDouble(),
        label: 'Back to the walk, ${Breed.called()} is waiting!',
        tintColor: '#D9824F',
        soundPath: switch (_chains[alarmId]?.sound) {
          final String p when p.isNotEmpty => p,
          _ => null,
        },
      );
      if (old != null) await _kill(old);
    } catch (_) {
      // Not authorized or AlarmKit refused; the chain still rings.
    } finally {
      _renewing = false;
    }
  }

  Future<void> _stopGuard() async {
    _guardTimer?.cancel();
    _guardTimer = null;
    _guardFor = null;
    final id = _guardId;
    _guardId = null;
    if (id != null) await _kill(id);
  }

  @override
  bool get appPlaysTone => true;

  @override
  Stream<void> get changes => _kit.alarmUpdates().map((_) {});
}

class _Chain {
  _Chain({
    required this.ids,
    required this.times,
    required this.snoozeRings,
    required this.snoozesBefore,
    required this.sound,
    this.snoozeMinutes = 0,
  });

  final List<String> ids;
  final List<DateTime> times;

  /// How many snoozes the first ring offers.
  final int snoozeRings;

  /// Snoozes already used in the app before this chain was armed.
  final int snoozesBefore;
  final String sound;
  final int snoozeMinutes;

  Map<String, dynamic> toJson() => {
        'ids': ids,
        'times': [for (final t in times) t.millisecondsSinceEpoch],
        'snoozeRings': snoozeRings,
        'snoozesBefore': snoozesBefore,
        'sound': sound,
        'snoozeMinutes': snoozeMinutes,
      };

  factory _Chain.fromJson(Map<String, dynamic> j) => _Chain(
        ids: (j['ids'] as List).cast<String>(),
        times: [
          for (final t in (j['times'] as List).cast<int>())
            DateTime.fromMillisecondsSinceEpoch(t),
        ],
        snoozeRings: j['snoozeRings'] as int,
        snoozesBefore: j['snoozesBefore'] as int,
        sound: j['sound'] as String,
        snoozeMinutes: j['snoozeMinutes'] as int? ?? 0,
      );
}

/// Browser preview and tests: nothing rings outside the app.
class PreviewAlarmPlatform implements AlarmPlatform {
  final armed = <int, DateTime>{};
  final _changes = StreamController<void>.broadcast();

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> arm(AlarmConfig alarm, DateTime at,
          {int snoozesLeft = maxSnoozes}) async =>
      armed[alarm.id] = at;

  @override
  int snoozesTakenOutside(int alarmId, DateTime now) => 0;

  @override
  Future<void> disarm(int alarmId) async => armed.remove(alarmId);

  @override
  Future<void> handOverToApp(int alarmId) async {}

  @override
  Future<void> appLeft() async {}

  @override
  bool get appPlaysTone => true;

  @override
  Stream<void> get changes => _changes.stream;
}
