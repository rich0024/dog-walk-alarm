import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'screens/alarm_list_screen.dart';
import 'screens/ringing_screen.dart';
import 'screens/snoozed_screen.dart';
import 'services/alarm_controller.dart';
import 'services/alarm_scope.dart';
import 'services/alarm_tone.dart';
import 'services/ring_log.dart';
import 'theme.dart';

class DogWalkApp extends StatelessWidget {
  const DogWalkApp({super.key, required this.controller});

  final AlarmController controller;

  @override
  Widget build(BuildContext context) {
    return AlarmScope(
      controller: controller,
      child: MaterialApp(
        title: 'Dog Walk Alarm',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AppShell(),
      ),
    );
  }
}

/// Shows the alarm list, the ringing screen or the snooze screen, depending
/// on the alarm state, and keeps that state fresh while the app is open.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  final _tone = AlarmTone();
  Timer? _tick;
  bool _foreground = true;

  AlarmController get _c => AlarmScope.read(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick = Timer.periodic(const Duration(seconds: 2), (_) => _c.refresh());
    // Follow the controller directly too, not only through rebuilds: the
    // win happens on the walk screen pushed above this one, and the tone
    // must stop then even if this screen doesn't rebuild.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _listening = _c..addListener(_syncTone);
    });
  }

  AlarmController? _listening;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _listening?.removeListener(_syncTone);
    _tick?.cancel();
    _tone.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    RingLog.add('app ${state.name}');
    if (_foreground) _c.refresh();
    _syncTone();
  }

  /// Ring inside the app when the platform leaves that to us. On iOS the
  /// tone keeps playing when the app is left (background audio), so leaving
  /// never silences a ringing alarm.
  void _syncTone() {
    final c = _c;
    final alarm = c.ringingAlarm;
    if (c.phase == RingPhase.ringing && alarm != null) {
      if (_foreground) c.handOverToApp();
      if (c.platform.appPlaysTone) _tone.play(alarm.sound);
    } else {
      _tone.stop();
      c.platform.appLeft();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AlarmScope.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncTone();
    });
    return switch (c.phase) {
      RingPhase.idle => AlarmListScreen(controller: c),
      RingPhase.ringing => RingingScreen(controller: c),
      RingPhase.snoozed => SnoozedScreen(controller: c),
    };
  }
}
