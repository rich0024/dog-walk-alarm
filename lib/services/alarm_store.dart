import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/alarm_config.dart';

/// Where alarms and the current ring session are kept between launches.
abstract interface class AlarmStore {
  Future<List<AlarmConfig>> loadAlarms();
  Future<void> saveAlarms(List<AlarmConfig> alarms);
  Future<RingSession?> loadSession();
  Future<void> saveSession(RingSession? session);
}

/// Saves to the device with shared_preferences.
class PrefsAlarmStore implements AlarmStore {
  PrefsAlarmStore([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const _alarmsKey = 'alarms.v1';
  static const _sessionKey = 'ringSession.v1';

  final SharedPreferencesAsync _prefs;

  @override
  Future<List<AlarmConfig>> loadAlarms() async {
    final raw = await _prefs.getString(_alarmsKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return [
      for (final item in list)
        AlarmConfig.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> saveAlarms(List<AlarmConfig> alarms) => _prefs.setString(
    _alarmsKey,
    jsonEncode([for (final a in alarms) a.toJson()]),
  );

  @override
  Future<RingSession?> loadSession() async {
    final raw = await _prefs.getString(_sessionKey);
    if (raw == null) return null;
    return RingSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> saveSession(RingSession? session) => session == null
      ? _prefs.remove(_sessionKey)
      : _prefs.setString(_sessionKey, jsonEncode(session.toJson()));
}

/// Keeps everything in memory, for tests and the browser preview.
class MemoryAlarmStore implements AlarmStore {
  List<AlarmConfig> alarms = [];
  RingSession? session;

  @override
  Future<List<AlarmConfig>> loadAlarms() async => [...alarms];

  @override
  Future<void> saveAlarms(List<AlarmConfig> value) async => alarms = [...value];

  @override
  Future<RingSession?> loadSession() async => session;

  @override
  Future<void> saveSession(RingSession? value) async => session = value;
}
