import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../game/accessories.dart';
import '../game/breeds.dart';
import '../game/stages.dart';
import '../game/wardrobe.dart';
import '../models/alarm_config.dart';
import '../services/alarm_controller.dart';
import '../theme.dart';
import '../widgets/dog_sprite.dart';
import '../widgets/pill_button.dart';
import '../widgets/scene_background.dart';
import 'alarm_editor.dart';
import 'dog_picker_screen.dart';
import 'format.dart';
import 'privacy_screen.dart';
import 'walks_screen.dart';

class AlarmListScreen extends StatefulWidget {
  const AlarmListScreen({super.key, required this.controller});

  final AlarmController controller;

  @override
  State<AlarmListScreen> createState() => _AlarmListScreenState();
}

class _AlarmListScreenState extends State<AlarmListScreen> {
  late final Timer _minuteTimer;

  Future<void> _walk() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const WalksScreen()),
      );

  @override
  void initState() {
    super.initState();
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
                const SizedBox(height: 14),
                _DressUpCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const DogPickerScreen()),
                  ),
                ),
                const SizedBox(height: 14),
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
                Center(
                  child: SizedBox(
                    width: 210,
                    child: PillButton(
                      primary: false,
                      height: 46,
                      label: 'Walks',
                      icon: 'icon_paw',
                      onPressed: _walk,
                    ),
                  ),
                ),
                // The App Store asks for the policy to be easy to find in the app.
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const PrivacyScreen()),
                    ),
                    child: Text('Privacy policy',
                        style: nunito(14, 700, color: Palette.cream)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The dog awake in what it wears, with its name: the way in to
/// dressing it up.
class _DressUpCard extends StatelessWidget {
  const _DressUpCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(
          [Breed.dogName, Breed.current, Wearing.current, Wardrobe.stars]),
      builder: (context, _) => Semantics(
        button: true,
        label: 'Dress up ${Breed.called()}',
        child: Material(
          color: Palette.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: Palette.orange, width: 2),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 16, 4),
              child: Row(
                children: [
                  const DogSprite('walk', height: 104),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Breed.dogName.value.trim().isEmpty
                              ? 'Your dog'
                              : Breed.dogName.value.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: nunito(21, 800),
                        ),
                        Text('Tap to dress up',
                            style: nunito(15, 700, color: Palette.orange)),
                      ],
                    ),
                  ),
                  const Icon(Icons.star_rounded,
                      color: Palette.orange, size: 22),
                  Text('${Wardrobe.stars.value}', style: nunito(18, 800)),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right_rounded,
                      color: Palette.cream, size: 28),
                ],
              ),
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
                      Text('${daysSummary(alarm)}  ·  ${walkLabel(alarm.walk)}',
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
          Text('Set one, and walk ${Breed.called()} to turn it off.',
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

/// "Pine Lake Trail walk" or "Random walk", for an alarm's walk setting.
String walkLabel(String walk) =>
    walk == Stage.random ? 'Random walk' : '${Scene.byName(walk).label} walk';
