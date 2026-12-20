import '../audio_ext.dart';

/// The alarm tones bundled with the app.
enum AlarmSound {
  gentle('Gentle', 'alarm_gentle_loop'),
  playful('Playful', 'alarm_playful_loop'),
  bells('Bells', 'alarm_bells_loop'),
  birds('Birdsong', 'alarm_birds_loop'),
  musicBox('Music box', 'alarm_musicbox_loop');

  const AlarmSound(this.label, this.fileStem);

  final String label;
  final String fileStem;

  /// Full asset path of the tone, for the Android alarm service.
  String get androidAsset => 'assets/audio/alarms/$fileStem.m4a';

  /// Full asset path of the tone, for AlarmKit (needs a .caf under 30 s).
  String get iosAsset => 'assets/audio/alarms/$fileStem.caf';

  /// Path relative to `assets/audio/`, for in-app playback.
  String get inAppFile => 'alarms/$fileStem.$audioExt';

  static AlarmSound byName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => gentle);
}

/// How many times a ringing alarm can be snoozed before the walk is required.
const int maxSnoozes = 2;

/// Allowed snooze lengths, in minutes.
const int minSnoozeMinutes = 5;
const int maxSnoozeMinutes = 10;

/// One alarm the user has set.
class AlarmConfig {
  const AlarmConfig({
    required this.id,
    required this.hour,
    required this.minute,
    this.weekdays = const {},
    this.enabled = true,
    this.snoozeMinutes = 8,
    this.sound = AlarmSound.gentle,
    this.walk = 'pineLake',
    this.walkLength = 'normal',
    this.armedFor,
  });

  final int id;
  final int hour;
  final int minute;

  /// Days it repeats on, as [DateTime.weekday] values (1 = Monday).
  /// Empty means it rings once and then switches itself off.
  final Set<int> weekdays;
  final bool enabled;
  final int snoozeMinutes;
  final AlarmSound sound;

  /// Where the walk that stops it happens: a scene name, or "random".
  final String walk;

  /// How long the walk is: a [WalkLength] name (short, normal, long).
  final String walkLength;

  /// The moment the alarm is currently scheduled to ring, if it is armed.
  final DateTime? armedFor;

  bool get repeats => weekdays.isNotEmpty;

  /// The first time after [from] this alarm should ring.
  DateTime nextOccurrence(DateTime from) {
    for (var d = 0; d <= 7; d++) {
      final day = DateTime(from.year, from.month, from.day + d, hour, minute);
      if (!day.isAfter(from)) continue;
      if (weekdays.isEmpty || weekdays.contains(day.weekday)) return day;
    }
    // Unreachable for a valid weekday set, but keep a sane fallback.
    return DateTime(from.year, from.month, from.day + 1, hour, minute);
  }

  AlarmConfig copyWith({
    int? hour,
    int? minute,
    Set<int>? weekdays,
    bool? enabled,
    int? snoozeMinutes,
    AlarmSound? sound,
    String? walk,
    String? walkLength,
    DateTime? Function()? armedFor,
  }) {
    return AlarmConfig(
      id: id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      weekdays: weekdays ?? this.weekdays,
      enabled: enabled ?? this.enabled,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      sound: sound ?? this.sound,
      walk: walk ?? this.walk,
      walkLength: walkLength ?? this.walkLength,
      armedFor: armedFor != null ? armedFor() : this.armedFor,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'weekdays': weekdays.toList()..sort(),
        'enabled': enabled,
        'snoozeMinutes': snoozeMinutes,
        'sound': sound.name,
        'walk': walk,
        'walkLength': walkLength,
        'armedFor': armedFor?.millisecondsSinceEpoch,
      };

  factory AlarmConfig.fromJson(Map<String, dynamic> json) {
    final armed = json['armedFor'] as int?;
    return AlarmConfig(
      id: json['id'] as int,
      hour: json['hour'] as int,
      minute: json['minute'] as int,
      weekdays: {...(json['weekdays'] as List? ?? const []).cast<int>()},
      enabled: json['enabled'] as bool? ?? true,
      snoozeMinutes: (json['snoozeMinutes'] as int? ?? 8)
          .clamp(minSnoozeMinutes, maxSnoozeMinutes),
      sound: AlarmSound.byName(json['sound'] as String?),
      walk: json['walk'] as String? ?? 'pineLake',
      walkLength: json['walkLength'] as String? ?? 'normal',
      armedFor:
          armed == null ? null : DateTime.fromMillisecondsSinceEpoch(armed),
    );
  }
}

/// A ringing (or snoozed) alarm that has not been walked off yet.
class RingSession {
  const RingSession({
    required this.alarmId,
    required this.firstRangAt,
    required this.ringAt,
    this.snoozesUsed = 0,
  });

  final int alarmId;

  /// When the alarm first went off; used to give up on stale sessions.
  final DateTime firstRangAt;

  /// When it rings (again). In the future while snoozed.
  final DateTime ringAt;
  final int snoozesUsed;

  int get snoozesLeft => maxSnoozes - snoozesUsed;

  RingSession copyWith({DateTime? ringAt, int? snoozesUsed}) => RingSession(
        alarmId: alarmId,
        firstRangAt: firstRangAt,
        ringAt: ringAt ?? this.ringAt,
        snoozesUsed: snoozesUsed ?? this.snoozesUsed,
      );

  Map<String, dynamic> toJson() => {
        'alarmId': alarmId,
        'firstRangAt': firstRangAt.millisecondsSinceEpoch,
        'ringAt': ringAt.millisecondsSinceEpoch,
        'snoozesUsed': snoozesUsed,
      };

  factory RingSession.fromJson(Map<String, dynamic> json) => RingSession(
        alarmId: json['alarmId'] as int,
        firstRangAt:
            DateTime.fromMillisecondsSinceEpoch(json['firstRangAt'] as int),
        ringAt: DateTime.fromMillisecondsSinceEpoch(json['ringAt'] as int),
        snoozesUsed: json['snoozesUsed'] as int? ?? 0,
      );
}
