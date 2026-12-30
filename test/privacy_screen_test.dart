import 'package:dog_walk_alarm/screens/alarm_list_screen.dart';
import 'package:dog_walk_alarm/services/alarm_controller.dart';
import 'package:dog_walk_alarm/services/alarm_platform.dart';
import 'package:dog_walk_alarm/services/alarm_store.dart';
import 'package:dog_walk_alarm/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the privacy policy opens from the alarm list, on a small phone',
      (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = AlarmController(
        store: MemoryAlarmStore(), platform: PreviewAlarmPlatform());
    await tester.pumpWidget(MaterialApp(
        theme: buildTheme(), home: AlarmListScreen(controller: c)));
    await tester.tap(find.text('Privacy policy'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('does not collect, share or sell'),
        findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
