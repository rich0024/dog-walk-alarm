import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../game/breeds.dart';
import '../screens/format.dart';
import 'alarm_controller.dart';

/// Keeps the home screen widget (next alarm, dog asleep) up to date. The
/// widget itself is native: android/.../NextAlarmWidget.kt, and on iOS the
/// widget extension in ios/NextAlarmWidget/.
class HomeScreenWidget {
  HomeScreenWidget._();

  /// Must match the App Group set on the Runner and the widget extension.
  static const appGroup = 'group.com.rich0024.dogWalkAlarm';
  static const _android = 'NextAlarmWidget';
  static const _ios = 'NextAlarmWidget';

  /// Starts following [c] and the chosen dog.
  static void follow(AlarmController c) {
    if (kIsWeb) return;
    void sync() => update(c.nextRing, DateTime.now());
    c.addListener(sync);
    Breed.current.addListener(sync);
    Breed.dogName.addListener(sync);
    HomeWidget.setAppGroupId(appGroup).catchError((_) => null);
    sync();
  }

  /// What the widget shows for an alarm at [next], seen at [now].
  @visibleForTesting
  static ({String time, String when, String line}) texts(
      DateTime? next, DateTime now) {
    final dog = Breed.called(capital: true);
    if (next == null) {
      return (time: 'No alarm', when: 'Tap to set one', line: '$dog is dreaming');
    }
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(next.year, next.month, next.day);
    final days = day.difference(today).inDays;
    final when = switch (days) {
      0 => 'Today',
      1 => 'Tomorrow',
      _ => longDate(next).split(',').first,
    };
    return (
      time: '${clock(next)} ${amPm(next.hour)}',
      when: when,
      line: '$dog is asleep until then',
    );
  }

  static Future<void> update(DateTime? next, DateTime now) async {
    final t = texts(next, now);
    try {
      await Future.wait([
        HomeWidget.saveWidgetData<String>('next_time', t.time),
        HomeWidget.saveWidgetData<String>('next_when', t.when),
        HomeWidget.saveWidgetData<String>('dog_line', t.line),
        HomeWidget.saveWidgetData<String>('dog', Breed.current.value.name),
      ]);
      await HomeWidget.updateWidget(androidName: _android, iOSName: _ios);
    } catch (_) {
      // No widget support here (tests, or iOS without the extension).
    }
  }
}
