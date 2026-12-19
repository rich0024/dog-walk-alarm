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
  Future<void> arm(AlarmConfig alarm, DateTime at);

  /// Cancel [alarmId] and stop it if it is ringing now.
  Future<void> disarm(int alarmId);

  /// The app is on screen showing the ringing alarm. On iOS this stops the
  /// system alert, and the app plays the tone itself.
  Future<void> handOverToApp(int alarmId);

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
  Future<void> arm(AlarmConfig alarm, DateTime at) async {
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
  Future<void> disarm(int alarmId) => android_alarm.Alarm.stop(alarmId);

  @override
  Future<void> handOverToApp(int alarmId) async {}

  @override
  bool get appPlaysTone => false;

  @override
  Stream<void> get changes => android_alarm.Alarm.ringing.map((_) {});
}

/// iOS 26+: AlarmKit, which rings through Do Not Disturb and when the app
/// was closed. AlarmKit always offers a system Stop button, so each alarm is
/// armed with a chain of follow-up alarms ([followUps] of them, every
/// [followUpGap]). Stopping one on the lock screen only buys a short break;
/// finishing the walk cancels the rest.
class IosAlarmPlatform implements AlarmPlatform {
  IosAlarmPlatform([SharedPreferencesAsync? prefs])
      : _prefs = prefs ?? SharedPreferencesAsync();

  static const followUps = 15;
  static const followUpGap = Duration(minutes: 2);
  static const _idsKey = 'alarmkit.ids.v1';

  final SharedPreferencesAsync _prefs;
  final _kit = kit.FlutterAlarmkit();

  /// App alarm id -> AlarmKit UUIDs armed for it.
  Map<int, List<String>> _ids = {};

  @override
  Future<void> init() async {
    final raw = await _prefs.getString(_idsKey);
    if (raw != null) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _ids = {
        for (final e in map.entries)
          int.parse(e.key): (e.value as List).cast<String>(),
      };
    }
  }

  Future<void> _saveIds() => _prefs.setString(
      _idsKey, jsonEncode({for (final e in _ids.entries) '${e.key}': e.value}));

  @override
  Future<bool> requestPermissions() => _kit.requestAuthorization();

  @override
  Future<void> arm(AlarmConfig alarm, DateTime at) async {
    await _cancel(alarm.id);
    final ids = <String>[];
    for (var i = 0; i <= followUps; i++) {
      final when = at.add(followUpGap * i);
      ids.add(await _kit.scheduleOneShotAlarm(
        timestamp: when.millisecondsSinceEpoch.toDouble(),
        label: i == 0 ? 'Time for a walk!' : 'Still time for a walk!',
        tintColor: '#D9824F',
        soundPath: alarm.sound.iosAsset,
      ));
    }
    _ids[alarm.id] = ids;
    await _saveIds();
  }

  Future<void> _cancel(int alarmId) async {
    final ids = _ids.remove(alarmId) ?? const [];
    for (final id in ids) {
      try {
        await _kit.stopAlarm(alarmId: id);
        await _kit.cancelAlarm(alarmId: id);
      } catch (_) {
        // Already gone; nothing to cancel.
      }
    }
  }

  @override
  Future<void> disarm(int alarmId) async {
    await _cancel(alarmId);
    await _saveIds();
  }

  @override
  Future<void> handOverToApp(int alarmId) async {
    final mine = _ids[alarmId]?.toSet() ?? const <String>{};
    for (final a in await _kit.getAlarms()) {
      if (mine.contains(a.id) && a.state == kit.AlarmState.alerting) {
        await _kit.stopAlarm(alarmId: a.id);
      }
    }
  }

  @override
  bool get appPlaysTone => true;

  @override
  Stream<void> get changes => _kit.alarmUpdates().map((_) {});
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
  Future<void> arm(AlarmConfig alarm, DateTime at) async => armed[alarm.id] = at;

  @override
  Future<void> disarm(int alarmId) async => armed.remove(alarmId);

  @override
  Future<void> handOverToApp(int alarmId) async {}

  @override
  bool get appPlaysTone => true;

  @override
  Stream<void> get changes => _changes.stream;
}
