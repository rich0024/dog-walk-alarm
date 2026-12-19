import 'package:material_ui/material_ui.dart';

import 'alarm_controller.dart';

/// Makes the [AlarmController] available to every screen.
class AlarmScope extends InheritedNotifier<AlarmController> {
  const AlarmScope(
      {super.key, required AlarmController controller, required super.child})
      : super(notifier: controller);

  static AlarmController of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<AlarmScope>()!
      .notifier!;

  /// Read without rebuilding when it changes.
  static AlarmController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AlarmScope>()!.notifier!;
}
