import 'package:dog_walk_alarm/screens/alarm_editor.dart';
import 'package:dog_walk_alarm/services/alarm_controller.dart';
import 'package:dog_walk_alarm/services/alarm_platform.dart';
import 'package:dog_walk_alarm/services/alarm_store.dart';
import 'package:dog_walk_alarm/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The form must be usable to the last option, with Save always in reach.
void main() {
  setUpAll(() async {
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'));
    await font.load();
  });

  const phones = {
    'iPhone 12': (Size(390, 844), 47.0, 34.0, 1.0),
    'iPhone 12, large text': (Size(390, 844), 47.0, 34.0, 1.35),
    'iPhone SE': (Size(375, 667), 20.0, 0.0, 1.0),
  };

  for (final MapEntry(key: name, value: (size, top, bottom, text))
      in phones.entries) {
    testWidgets('an alarm can be filled in and saved on $name', (t) async {
      t.view.devicePixelRatio = 3;
      t.view.physicalSize = size * 3;
      t.view.padding = FakeViewPadding(top: top * 3, bottom: bottom * 3);
      t.view.viewPadding = FakeViewPadding(top: top * 3, bottom: bottom * 3);
      t.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);

      final c = AlarmController(
        store: MemoryAlarmStore(),
        platform: PreviewAlarmPlatform(),
        clock: () => DateTime(2026, 12, 17, 6),
      );
      await c.load();
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAlarmEditor(context, controller: c),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);

      expect(t.getTopLeft(find.text('New alarm')).dy, greaterThan(top));
      final save = find.widgetWithText(FilledButton, 'Save');
      expect(t.getBottomLeft(save).dy, lessThanOrEqualTo(size.height - bottom));

      // The last option scrolls into view above Save.
      final random = find.text('Random');
      await t.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -900),
      );
      await t.pumpAndSettle();
      expect(t.getBottomLeft(random).dy, lessThan(t.getTopLeft(save).dy));
      await t.tap(random);
      await t.pump();

      await t.tap(save);
      await t.pumpAndSettle();
      expect(c.alarms.single.walk, 'random');
      expect(save, findsNothing);
    });
  }
}
