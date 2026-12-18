import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/alarm_config.dart';
import '../services/alarm_controller.dart';
import '../services/best_walk.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';
import '../widgets/pill_button.dart';
import '../widgets/scene_background.dart';
import 'alarm_editor.dart';
import 'format.dart';
import 'walk_screen.dart';

class AlarmListScreen extends StatefulWidget {
  const AlarmListScreen({super.key, required this.controller});

  final AlarmController controller;

  @override
  State<AlarmListScreen> createState() => _AlarmListScreenState();
}

class _AlarmListScreenState extends State<AlarmListScreen> {
  late final Timer _minuteTimer;

  /// The longest walk so far, in metres (0 before the first one).
  double _best = 0;

  Future<void> _loadBest() async {
    final b = await const BestWalk().load();
    if (mounted) setState(() => _best = b);
  }

  Future<void> _walk() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const WalkScreen(practice: true)),
    );
    _loadBest();
  }

  @override
  void initState() {
    super.initState();
    _loadBest();
    // Keeps "Next alarm in ..." current.
    _minuteTimer =
        Timer.periodic(const Duration(seconds: 20), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _minuteTimer.cancel();
    super.dispose();
  }

  Future<void> _edit([AlarmConfig? alarm]) async {
    final c = widget.controller;
    if (alarm == null) await c.requestPermissions();
    if (!mounted) return;
    await showAlarmEditor(context, controller: c, alarm: alarm);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final next = c.nextRing;
    return Scaffold(
      body: SceneBackground(
        dog: const DogSprite('sleep', height: 420),
        dogHeight: 420,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Alarms', style: nunito(34, 800))),
                    _RoundIconButton(
                      icon: 'icon_plus',
                      tooltip: 'Add alarm',
                      onPressed: () => _edit(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Image.asset('assets/images/ui/icons/icon_moon.png',
                      width: 22, color: Palette.cream),
                  const SizedBox(width: 10),
                  Text(
                    next == null
                        ? 'No alarms on'
                        : 'Next alarm in ${untilText(DateTime.now(), next)}',
                    style: nunito(17, 600),
                  ),
                ]),
                const SizedBox(height: 18),
                Expanded(
                  child: c.alarms.isEmpty
                      ? Align(
                          alignment: Alignment.topCenter,
                          child: _EmptyHint(onAdd: () => _edit()),
                        )
                      : ListView.separated(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          itemCount: c.alarms.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (_, i) => _AlarmCard(
                            alarm: c.alarms[i],
                            onTap: () => _edit(c.alarms[i]),
                            onToggle: (v) => c.setEnabled(c.alarms[i], v),
                          ),
                        ),
                ),
                if (_best > 0)
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xCC24232A),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('Best walk  ${_best.toStringAsFixed(1)} m',
                          style: nunito(15, 800)),
                    ),
                  ),
                Center(
                  child: SizedBox(
                    width: 210,
                    child: PillButton(
                      primary: false,
                      height: 46,
                      label: 'Endless walk',
                      icon: 'icon_paw',
                      onPressed: _walk,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton(
      {required this.icon, required this.onPressed, required this.tooltip});

  final String icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Palette.orange,
        shape: const CircleBorder(
            side: BorderSide(color: Palette.cream, width: 2)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Image.asset('assets/images/ui/icons/$icon.png',
                width: 26, color: Palette.cream),
          ),
        ),
      ),
    );
  }
}

class _AlarmCard extends StatelessWidget {
  const _AlarmCard(
      {required this.alarm, required this.onTap, required this.onToggle});

  final AlarmConfig alarm;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final dim = alarm.enabled ? 1.0 : 0.6;
    return Material(
      color: Palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0x33F1E8D8)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 14, 14),
          child: Row(
            children: [
              Expanded(
                child: Opacity(
                  opacity: dim,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(TextSpan(children: [
                        TextSpan(
                            text: '${hour12(alarm.hour)}:${two(alarm.minute)}',
                            style: nunito(40, 800)),
                        TextSpan(
                            text: ' ${amPm(alarm.hour)}',
                            style: nunito(18, 700)),
                      ])),
                      const SizedBox(height: 2),
                      Text('${daysSummary(alarm)}  ·  walk 10 m to stop',
                          style: nunito(14, 600, color: Palette.muted)),
                    ],
                  ),
                ),
              ),
              Switch(value: alarm.enabled, onChanged: onToggle),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Palette.card,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('No alarms yet', style: nunito(22, 800)),
          const SizedBox(height: 6),
          Text('Set one, and walk the dog 10 m to turn it off.',
              textAlign: TextAlign.center,
              style: nunito(15, 600, color: Palette.muted)),
          const SizedBox(height: 16),
          PillLike(onTap: onAdd),
        ],
      ),
    );
  }
}

class PillLike extends StatelessWidget {
  const PillLike({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
            backgroundColor: Palette.orange,
            foregroundColor: Palette.cream,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)),
        child: Text('Add an alarm', style: nunito(17, 800)),
      );
}
