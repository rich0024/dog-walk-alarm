import '../models/alarm_config.dart';

String hour12(int hour) => '${hour % 12 == 0 ? 12 : hour % 12}';
String two(int n) => n.toString().padLeft(2, '0');
String amPm(int hour) => hour < 12 ? 'AM' : 'PM';
String clock(DateTime t) => '${hour12(t.hour)}:${two(t.minute)}';

const _dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _dayLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String dayLetter(int weekday) => _dayShort[weekday - 1].substring(0, 1);

String daysSummary(AlarmConfig a) {
  final d = a.weekdays;
  if (d.isEmpty) return 'Once';
  if (d.length == 7) return 'Every day';
  if (d.length == 5 && !d.contains(6) && !d.contains(7)) return 'Weekdays';
  if (d.length == 2 && d.contains(6) && d.contains(7)) return 'Sat, Sun';
  return ([...d]..sort()).map((w) => _dayShort[w - 1]).join(', ');
}

String longDate(DateTime t) =>
    '${_dayLong[t.weekday - 1]}, ${_months[t.month - 1]} ${t.day}';

String untilText(DateTime from, DateTime to) {
  final mins = (to.difference(from).inSeconds / 60).ceil();
  final h = mins ~/ 60, m = mins % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

/// A walk time such as "0:23.4" or "2:05.0".
String walkTime(double seconds) {
  final tenths = (seconds * 10).round();
  final m = tenths ~/ 600, s = (tenths % 600) / 10;
  return '$m:${s.toStringAsFixed(1).padLeft(4, '0')}';
}
