import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/alarm_config.dart';
import 'alarm_platform.dart';
import 'ring_log.dart';
import 'alarm_store.dart';

enum RingPhase { idle, ringing, snoozed }

typedef Clock = DateTime Function();

/// Owns the alarms and the ring/snooze/walk flow.
///
/// Whether an alarm is ringing is decided here from stored times, not from
/// platform callbacks, so the app shows the right screen however it was
/// opened (full-screen intent, notification, AlarmKit, or the app icon).
class AlarmController extends ChangeNotifier {
  AlarmController({required this.store, required this.platform, Clock? clock})
    : _now = clock ?? DateTime.now;

  /// A ring that nobody walked off within this window is dropped and the
  /// alarm moves on to its next time.
  static const staleAfter = Duration(hours: 2);

  final AlarmStore store;
  final AlarmPlatform platform;
  final Clock _now;

  List<AlarmConfig> _alarms = [];
  RingSession? _session;
  StreamSubscription<void>? _platformSub;

  /// Every change runs after the one before it finishes. The clock check
  /// runs every few seconds, and must not see a half-finished walk-off
  /// (session cleared, alarm not yet moved on) and start the ring again.
  Future<void> _queue = Future.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  List<AlarmConfig> get alarms => List.unmodifiable(_alarms);
  RingSession? get session => _session;

  AlarmConfig? get ringingAlarm =>
      _session == null ? null : _byId(_session!.alarmId);

  RingPhase get phase {
    final s = _session;
    if (s == null) return RingPhase.idle;
    return s.ringAt.isAfter(_now()) ? RingPhase.snoozed : RingPhase.ringing;
  }

  /// The soonest time any enabled alarm will ring, for "Next alarm in ...".
  DateTime? get nextRing {
    DateTime? best;
    for (final a in _alarms) {
      final t = a.armedFor;
      if (!a.enabled || t == null) continue;
      if (best == null || t.isBefore(best)) best = t;
    }
    return best;
  }

  AlarmConfig? _byId(int id) {
    for (final a in _alarms) {
      if (a.id == id) return a;
    }
    return null;
  }

  Future<void> load() async {
    await platform.init();
    _alarms = await store.loadAlarms();
    _session = await store.loadSession();
    _platformSub = platform.changes.listen((_) => refresh());
    await refresh();
    await _serial(_sweep);
  }

  @override
  void dispose() {
    _platformSub?.cancel();
    super.dispose();
  }

  /// Re-check the clock: start a ring that is due, drop stale ones, and
  /// re-arm alarms whose time slipped past (phone off, etc.).
  Future<void> refresh() => _serial(() async {
    final now = _now();
    var changed = false;

    final s = _session;
    if (s != null &&
        (now.difference(s.firstRangAt) > staleAfter ||
            _byId(s.alarmId) == null)) {
      await _finishSession(s.alarmId);
      changed = true;
    } else if (s != null) {
      // Snoozes taken on the iOS lock screen count against the two allowed.
      final outside = platform.snoozesTakenOutside(s.alarmId, now)
          .clamp(0, maxSnoozes);
      if (outside > s.snoozesUsed) {
        _session = s.copyWith(snoozesUsed: outside);
        await store.saveSession(_session);
        changed = true;
      }
    }

    for (final a in [..._alarms]) {
      final t = a.armedFor;
      if (!a.enabled) continue;
      if (t == null) {
        await _arm(a, a.nextOccurrence(now));
        changed = true;
      } else if (!t.isAfter(now)) {
        if (_session == null && now.difference(t) <= staleAfter) {
          _session = RingSession(alarmId: a.id, firstRangAt: t, ringAt: t);
          RingLog.add('ring started (alarm ${a.id})');
          await store.saveSession(_session);
          changed = true;
        } else if (_session?.alarmId != a.id) {
          await _advance(a, now);
          changed = true;
        }
      }
    }
    if (changed) {
      await store.saveAlarms(_alarms);
      notifyListeners();
    }
  });

  Future<bool> requestPermissions() => platform.requestPermissions();

  int _nextId() => _alarms.fold<int>(0, (m, a) => a.id > m ? a.id : m) + 1;

  Future<AlarmConfig> addAlarm({
    required int hour,
    required int minute,
    Set<int> weekdays = const {},
    int snoozeMinutes = 8,
    AlarmSound sound = AlarmSound.gentle,
    String walk = 'pineLake',
    String walkLength = 'normal',
  }) => _serial(() async {
    final alarm = AlarmConfig(
      id: _nextId(),
      hour: hour,
      minute: minute,
      weekdays: weekdays,
      snoozeMinutes: snoozeMinutes,
      walk: walk,
      walkLength: walkLength,
      sound: sound,
    );
    _alarms = [..._alarms, alarm]..sort(_byTime);
    await _arm(alarm, alarm.nextOccurrence(_now()));
    await _saveAndNotify();
    return _byId(alarm.id)!;
  });

  Future<void> updateAlarm(AlarmConfig alarm) => _serial(() async {
    final ringingThis = _session?.alarmId == alarm.id;
    _replace(alarm);
    _alarms.sort(_byTime);
    if (!ringingThis) {
      if (alarm.enabled) {
        await _arm(alarm, alarm.nextOccurrence(_now()));
      } else {
        await _disarm(alarm);
      }
    }
    await _saveAndNotify();
  });

  Future<void> setEnabled(AlarmConfig alarm, bool enabled) =>
      updateAlarm(alarm.copyWith(enabled: enabled));

  /// Deleting is blocked while the alarm is ringing: walking is the only way
  /// to turn it off.
  Future<bool> deleteAlarm(AlarmConfig alarm) => _serial(() async {
    if (_session?.alarmId == alarm.id) return false;
    await platform.disarm(alarm.id);
    _alarms = _alarms.where((a) => a.id != alarm.id).toList();
    await _saveAndNotify();
    return true;
  });

  bool get canSnooze =>
      phase == RingPhase.ringing && (_session?.snoozesLeft ?? 0) > 0;

  Future<void> snooze() => _serial(() async {
    final s = _session;
    final alarm = ringingAlarm;
    if (s == null || alarm == null || !canSnooze) return;
    final at = _now().add(Duration(minutes: alarm.snoozeMinutes));
    _session = s.copyWith(ringAt: at, snoozesUsed: s.snoozesUsed + 1);
    RingLog.add('snooze ${s.snoozesUsed + 1} until $at');
    await platform.disarm(alarm.id);
    await platform.arm(alarm, at, snoozesLeft: _session!.snoozesLeft);
    _replace(alarm.copyWith(armedFor: () => at));
    await store.saveSession(_session);
    await _saveAndNotify();
  });

  /// "I'm up" while snoozed: ring now and go straight to the walk.
  Future<void> wakeUpEarly() => _serial(() async {
    final s = _session;
    if (s == null || phase != RingPhase.snoozed) return;
    _session = s.copyWith(ringAt: _now());
    await store.saveSession(_session);
    notifyListeners();
  });

  /// The dog reached the finish: stop the alarm and set up its next ring.
  Future<void> completeWalk() => _serial(() async {
    final s = _session;
    if (s == null) return;
    RingLog.add('walk won (alarm ${s.alarmId})');
    await _finishSession(s.alarmId);
    await _saveAndNotify();
  });

  Future<void> handOverToApp() async {
    final s = _session;
    if (s != null && phase == RingPhase.ringing) {
      await platform.handOverToApp(s.alarmId);
    }
  }

  Future<void> _finishSession(int alarmId) async {
    // The platform forgets the ring before cancelling it, so the ringing
    // screen can't hand it back to the app meanwhile. The session goes last,
    // so a kill mid-way restarts nothing that was already moved on.
    await platform.disarm(alarmId);
    final alarm = _byId(alarmId);
    if (alarm != null) await _advance(alarm, _now());
    _session = null;
    await store.saveSession(null);
    await _sweep();
  }

  /// Drop platform rings that belong to no armed or ringing alarm. Only a
  /// tidy-up: if it fails, the app must still open and the walk still count.
  Future<void> _sweep() async {
    try {
      await platform.sweep({
        for (final a in _alarms)
          if ((a.enabled && a.armedFor != null) || _session?.alarmId == a.id)
            a.id,
      });
    } catch (e) {
      debugPrint('[DogWalkAlarm] sweep failed: $e');
    }
  }

  /// Move [alarm] past a ring: next repeat day, or off if it was one-time.
  Future<void> _advance(AlarmConfig alarm, DateTime now) async {
    if (alarm.repeats) {
      await _arm(alarm, alarm.nextOccurrence(now));
    } else {
      await platform.disarm(alarm.id);
      _replace(alarm.copyWith(enabled: false, armedFor: () => null));
    }
  }

  Future<void> _arm(AlarmConfig alarm, DateTime at) async {
    await platform.arm(alarm, at);
    _replace(alarm.copyWith(armedFor: () => at));
  }

  Future<void> _disarm(AlarmConfig alarm) async {
    await platform.disarm(alarm.id);
    _replace(alarm.copyWith(armedFor: () => null));
  }

  void _replace(AlarmConfig alarm) {
    _alarms = [for (final a in _alarms) a.id == alarm.id ? alarm : a];
  }

  Future<void> _saveAndNotify() async {
    await store.saveAlarms(_alarms);
    notifyListeners();
  }

  static int _byTime(AlarmConfig a, AlarmConfig b) =>
      (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute);
}
