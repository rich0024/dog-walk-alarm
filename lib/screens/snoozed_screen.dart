import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/alarm_controller.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';
import '../widgets/pill_button.dart';
import '../widgets/scene_background.dart';
import 'format.dart';

class SnoozedScreen extends StatefulWidget {
  const SnoozedScreen({super.key, required this.controller});

  final AlarmController controller;

  @override
  State<SnoozedScreen> createState() => _SnoozedScreenState();
}

class _SnoozedScreenState extends State<SnoozedScreen> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    // Re-checks the clock so the alarm screen comes back when the snooze ends.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      widget.controller.refresh();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.session;
    final left = s?.snoozesLeft ?? 0;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SceneBackground(
          dog: const DogSprite('sleep', height: 420),
          dogHeight: 420,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                children: [
                  const SizedBox(height: 60),
                  Text('Snoozing', style: nunito(30, 700)),
                  Text(clock(DateTime.now()), style: nunito(104, 800)),
                  Text(
                    left == 0
                        ? 'No snoozes left'
                        : '$left snooze${left == 1 ? '' : 's'} left',
                    style: nunito(20, 700),
                  ),
                  if (s != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Rings again at ${clock(s.ringAt)}',
                      style: nunito(19, 600, color: Palette.muted),
                    ),
                  ],
                  const SizedBox(height: 34),
                  PillButton(
                    label: "I'm up",
                    icon: 'icon_sun',
                    height: 58,
                    onPressed: c.wakeUpEarly,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
