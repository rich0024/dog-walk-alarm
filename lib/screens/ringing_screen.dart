import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/alarm_controller.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';
import '../widgets/pill_button.dart';
import '../widgets/scene_background.dart';
import 'format.dart';
import '../game/dog_lines.dart';
import '../game/stages.dart';
import 'walk_screen.dart';

class RingingScreen extends StatefulWidget {
  const RingingScreen({super.key, required this.controller});

  final AlarmController controller;

  @override
  State<RingingScreen> createState() => _RingingScreenState();
}

class _RingingScreenState extends State<RingingScreen> {
  late final Timer _timer;
  final _line = DogLines.morning();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final now = DateTime.now();
    final left = c.session?.snoozesLeft ?? 0;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SceneBackground(
          dog: const DogSprite('wake', height: 470),
          dogHeight: 470,
          // Sits up on the hill, clear of the buttons.
          dogFeetY: 1400,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const SizedBox(height: 28),
                  Image.asset('assets/images/ui/icons/icon_bell.png',
                      width: 44, color: Palette.cream),
                  Text(clock(now), style: nunito(104, 800)),
                  Text(longDate(now), style: nunito(20, 700)),
                  const SizedBox(height: 6),
                  Text(_line,
                      textAlign: TextAlign.center, style: nunito(20, 700)),
                  const Spacer(),
                  PillButton(
                    label: 'Walk the dog',
                    icon: 'icon_paw',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => WalkScreen(
                                stage: Stage.forAlarm(
                                  c.ringingAlarm?.walk ?? 'pineLake',
                                  length: WalkLength.byName(
                                      c.ringingAlarm?.walkLength),
                                ),
                              )),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PillButton(
                    primary: false,
                    height: 56,
                    label: left > 0
                        ? 'Snooze  ·  $left left'
                        : 'No snoozes left',
                    icon: 'icon_snooze',
                    onPressed: c.canSnooze ? c.snooze : null,
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
