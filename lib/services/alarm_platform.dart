import 'dart:async';
import 'dart:convert';

import 'package:alarm/alarm.dart' as android_alarm;
import 'package:flutter/foundation.dart';
import 'package:flutter_alarmkit/flutter_alarmkit.dart' as kit;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/breeds.dart';
import '../game/stages.dart';
import 'ring_log.dart';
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

  /// Cancel anything armed at the platform level for alarms not in [keep].
  Future<void> sweep(Set<int> keep);

  /// The app is not showing a ringing alarm any more (snoozed, walked off).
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
  Future<void> sweep(Set<int> keep) async {}

  @override
  bool get appPlaysTone => false;

  @override
  Stream<void> get changes => android_alarm.Alarm.ringing.map((_) {});
}

/// iOS 26+: AlarmKit, which rings through Do Not Disturb and when the app
/// was closed. iOS draws its alarm screen itself (title, tint and buttons,
/// no pictures), so it only gets a "Wake up" button that opens the app on
/// its own ringing screen: the dog, Snooze and the walk, as on Android.
///
/// iOS always adds a Stop button too, and swiping its screen away stops the
/// ring. Each alarm is armed with more rings ([followUpOffsets]: every 30 s
/// for 10 minutes, then every 2 minutes), so that only buys a short break;
/// the walk cancels the rest. A snooze from the app is armed as a countdown, so the
/// lock screen shows the dog and the time left.
///
/// While the app is open on the ringing screen it plays the tone itself and
/// keeps a guard alarm [guardLead] ahead, renewed every [guardEvery]. If the
/// app is swiped away or left mid-ring, the guard rings within seconds.
class IosAlarmPlatform implements AlarmPlatform {
  IosAlarmPlatform([SharedPreferencesAsync? prefs, kit.FlutterAlarmkit? alarmkit])
      : _prefs = prefs ?? SharedPreferencesAsync(),
        _kit = alarmkit ?? kit.FlutterAlarmkit();

  /// Rings after the first: every [quickGap] for [quickFor], so swiping
  /// iOS's alarm screen away only buys that long, then every [followUpGap]
  /// until [chainFor] after the first ring.
  static const quickGap = Duration(seconds: 30);
  static const quickFor = Duration(minutes: 10);
  static const followUpGap = Duration(minutes: 2);
  static const chainFor = Duration(minutes: 30);

  static List<Duration> get followUpOffsets => [
        for (var t = quickGap; t <= quickFor; t += quickGap) t,
        for (var t = quickFor + followUpGap; t <= chainFor; t += followUpGap) t,
      ];
  static const guardLead = Duration(seconds: 10);
  static const guardEvery = Duration(seconds: 3);
  static const _key = 'alarmkit.chains.v2';
  static const _legacyKey = 'alarmkit.ids.v1';

  final SharedPreferencesAsync _prefs;
  final kit.FlutterAlarmkit _kit;

  /// Bumped whenever the guard is stopped, so a renewal that was already on
  /// its way cancels what it scheduled instead of leaving a stray ring.
  int _guardGen = 0;
  Future<void> _handing = Future.value();

  /// App alarm id -> the chain armed for it.
  Map<int, _Chain> _chains = {};

  Timer? _guardTimer;
  StreamSubscription<void>? _alertSub;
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

  // The app's sunset orange (AppColors.orange) fills the button; navy text
  // reads better on it than white.
  static const _tint = '#D9824F';
  static const _wakeUp = kit.AlarmButtonConfig(
    text: "Let's go",
    icon: 'pawprint.fill',
    textColor: '#24232A',
  );

  /// Short titles: the alarm screen cuts off long ones.
  static String _title({required bool again}) {
    final name = Breed.dogName.value.trim();
    if (name.isEmpty || name.length > 12) {
      return again ? 'Still time for a walk!' : 'Time for a walk!';
    }
    return again ? '$name is still waiting!' : '$name is ready for a walk!';
  }

  kit.AlarmMetadata get _dog => kit.AlarmMetadata(
        icon: 'asset:widget_dog_${Breed.current.value.name.toLowerCase()}',
        subtitle: '${Breed.called(capital: true)} is waiting for a walk',
      );

  Future<String> _ring(AlarmConfig alarm, DateTime t, String label) =>
      _kit.scheduleOneShotAlarm(
        timestamp: t.millisecondsSinceEpoch.toDouble(),
        label: label,
        tintColor: _tint,
        soundPath: alarm.sound.iosAsset,
        metadata: _dog,
        openAppButton: _wakeUp,
      );

  @override
  Future<void> arm(AlarmConfig alarm, DateTime at,
      {int snoozesLeft = maxSnoozes}) async {
    await _cancel(alarm.id);
    final ids = <String>[];
    final times = <DateTime>[];
    final untilRing = at.difference(DateTime.now());
    if (snoozesLeft < maxSnoozes && untilRing > Duration.zero) {
      // A snooze: count down on the lock screen with the dog.
      ids.add(await _kit.setCountdownAlarm(
        countdownDurationInSeconds: untilRing.inSeconds.clamp(1, 1 << 30),
        repeatDurationInSeconds: 0,
        label: _title(again: false),
        tintColor: _tint,
        soundPath: alarm.sound.iosAsset,
        metadata: _dog,
        openAppButton: _wakeUp,
        noPause: true,
        uiConfig: const kit.AlarmUIConfig(countdownTitle: 'Snoozing'),
      ));
    } else {
      ids.add(await _ring(alarm, at, _title(again: false)));
    }
    times.add(at);
    for (final offset in followUpOffsets) {
      final t = at.add(offset);
      try {
        ids.add(await _ring(alarm, t, _title(again: true)));
        times.add(t);
      } catch (e) {
        // AlarmKit refused (a limit on alarms, say): keep what is armed.
        debugPrint('[DogWalkAlarm] follow-up alarm failed: $e');
        break;
      }
    }
    RingLog.add('armed alarm ${alarm.id}: ${ids.length} rings from $at');
    _chains[alarm.id] = _Chain(
      ids: ids,
      times: times,
      snoozeRings: 0,
      snoozesBefore: maxSnoozes - snoozesLeft,
      sound: alarm.sound.iosAsset,
    );
    await _save();
  }

  /// Snoozes only happen in the app; the lock screen has none.
  @override
  int snoozesTakenOutside(int alarmId, DateTime now) => 0;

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
    // Forget the chain first, before any await, so nothing can restart the
    // guard for it while the rings are being cancelled.
    final c = _chains.remove(alarmId);
    RingLog.add('disarm alarm $alarmId: ${c?.ids.length ?? 0} rings');
    await _stopGuard();
    for (final id in c?.ids ?? const <String>[]) {
      await _kill(id);
    }
    await _save();
  }

  /// Cancels every AlarmKit alarm of this app that belongs to no chain
  /// still armed (e.g. rings left over from a walk finished just before the
  /// app was killed). Chains of alarms not in [keep] are dropped too.
  @override
  Future<void> sweep(Set<int> keep) async {
    for (final id in [..._chains.keys]) {
      if (!keep.contains(id)) {
        for (final ring in _chains.remove(id)!.ids) {
          await _kill(ring);
        }
      }
    }
    final known = {for (final c in _chains.values) ...c.ids, ?_guardId};
    for (final a in await _kit.getAlarms()) {
      if (!known.contains(a.id)) {
        RingLog.add('swept stray ring ${a.id} (${a.state.name})');
        await _kill(a.id);
      }
    }
    await _save();
  }

  @override
  Future<void> handOverToApp(int alarmId) {
    // One at a time: two overlapping calls would each start a guard.
    final next = _handing.then((_) => _handOver(alarmId));
    _handing = next.catchError((_) {});
    return next;
  }

  Future<void> _handOver(int alarmId) async {
    if (!_chains.containsKey(alarmId)) return; // disarmed meanwhile
    if (_guardFor != alarmId) RingLog.add('app took over alarm $alarmId');
    final mine = {...?_chains[alarmId]?.ids, ?_guardId};
    for (final a in await _kit.getAlarms()) {
      if (mine.contains(a.id) && a.state == kit.AlarmState.alerting) {
        await _kit.stopAlarm(alarmId: a.id);
      }
    }
    if (_guardFor != alarmId) {
      await _stopGuard();
      _guardFor = alarmId;
      // While our ringing screen is up, a chain ring that comes due would
      // show iOS's alarm screen over it: stop it as soon as it alerts.
      _alertSub = _kit.alarmUpdates().listen((_) async {
        final id = _guardFor;
        if (id == null) return;
        final mine = {...?_chains[id]?.ids, ?_guardId};
        for (final a in await _kit.getAlarms()) {
          if (mine.contains(a.id) && a.state == kit.AlarmState.alerting) {
            RingLog.add('stopped iOS ring over our screen');
            await _kit.stopAlarm(alarmId: a.id);
          }
        }
      });
      await _renewGuard();
      _guardTimer = Timer.periodic(guardEvery, (_) => _renewGuard());
    }
  }

  @override
  Future<void> appLeft() async {
    // Only called once the alarm is no longer ringing in the app (a ringing
    // alarm keeps playing in the background), so the guard can go.
    await _stopGuard();
  }

  bool _renewing = false;

  Future<void> _renewGuard() async {
    final alarmId = _guardFor;
    if (alarmId == null || _renewing) return;
    _renewing = true;
    final gen = _guardGen;
    try {
      final old = _guardId;
      final fresh = await _kit.scheduleOneShotAlarm(
        timestamp:
            DateTime.now().add(guardLead).millisecondsSinceEpoch.toDouble(),
        label: _title(again: true),
        tintColor: _tint,
        metadata: _dog,
        openAppButton: _wakeUp,
        soundPath: switch (_chains[alarmId]?.sound) {
          final String p when p.isNotEmpty => p,
          _ => null,
        },
      );
      if (gen != _guardGen || _guardFor != alarmId) {
        // Stopped while scheduling: this ring must not stay.
        await _kill(fresh);
        return;
      }
      _guardId = fresh;
      if (old != null) await _kill(old);
    } catch (e) {
      // Not authorized or AlarmKit refused; the chain still rings.
      debugPrint('[DogWalkAlarm] guard alarm failed: $e');
    } finally {
      _renewing = false;
    }
  }

  Future<void> _stopGuard() async {
    if (_guardFor != null) RingLog.add('guard stopped');
    _guardGen++;
    _guardTimer?.cancel();
    _guardTimer = null;
    await _alertSub?.cancel();
    _alertSub = null;
    _guardFor = null;
    final id = _guardId;
    _guardId = null;
    if (id != null) await _kill(id);
  }

  @override
  bool get appPlaysTone => true;

  @override
  Stream<void> get changes => _kit.alarmUpdates().map((e) {
        RingLog.add('iOS alarm update: $e');
      });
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
  Future<void> sweep(Set<int> keep) async {}

  @override
  bool get appPlaysTone => true;

  @override
  Stream<void> get changes => _changes.stream;
}
