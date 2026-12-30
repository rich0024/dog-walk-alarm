import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../game/stages.dart';
import '../game/wardrobe.dart';
import '../models/alarm_config.dart';
import '../services/alarm_controller.dart';
import '../theme.dart';
import 'format.dart';

/// Bottom sheet to add or change an alarm.
Future<void> showAlarmEditor(
  BuildContext context, {
  required AlarmController controller,
  AlarmConfig? alarm,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Palette.navy,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _AlarmEditor(controller: controller, alarm: alarm),
  );
}

class _AlarmEditor extends StatefulWidget {
  const _AlarmEditor({required this.controller, this.alarm});

  final AlarmController controller;
  final AlarmConfig? alarm;

  @override
  State<_AlarmEditor> createState() => _AlarmEditorState();
}

class _AlarmEditorState extends State<_AlarmEditor> {
  late int _hour;
  late int _minute;
  late Set<int> _days;
  late int _snooze;
  late AlarmSound _sound;
  late String _walk;
  late WalkLength _length;
  final _scroll = ScrollController();

  static const _sides = EdgeInsets.symmetric(horizontal: 24);

  @override
  void initState() {
    super.initState();
    final a = widget.alarm;
    _hour = a?.hour ?? 6;
    _minute = a?.minute ?? 30;
    _days = {...?a?.weekdays};
    _snooze = a?.snoozeMinutes ?? 8;
    _sound = a?.sound ?? AlarmSound.gentle;
    _walk = a?.walk ?? 'pineLake';
    _length = WalkLength.byName(a?.walkLength);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool get _ringingNow =>
      widget.alarm != null &&
      widget.controller.session?.alarmId == widget.alarm!.id;

  Future<void> _save() async {
    final c = widget.controller;
    final a = widget.alarm;
    if (a == null) {
      await c.addAlarm(
          hour: _hour,
          minute: _minute,
          weekdays: _days,
          snoozeMinutes: _snooze,
          sound: _sound,
          walk: _walk,
          walkLength: _length.name);
    } else {
      await c.updateAlarm(a.copyWith(
          hour: _hour,
          minute: _minute,
          weekdays: _days,
          snoozeMinutes: _snooze,
          sound: _sound,
          walk: _walk,
          walkLength: _length.name,
          enabled: true));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    await widget.controller.deleteAlarm(widget.alarm!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return SafeArea(
      child: Padding(
        // The sides are padded per section, so the scrollbar can sit in the
        // margin instead of over the options.
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: _sides,
              child: Row(children: [
                Expanded(
                  child: Text(widget.alarm == null ? 'New alarm' : 'Edit alarm',
                      style: nunito(24, 800)),
                ),
                if (widget.alarm != null && !_ringingNow)
                  IconButton(
                    tooltip: 'Delete alarm',
                    onPressed: _delete,
                    icon: Image.asset('assets/images/ui/icons/icon_trash.png',
                        width: 26, color: Palette.cream),
                  ),
              ]),
            ),
            Padding(
              padding: _sides,
              child: SizedBox(
                height: 180,
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: Brightness.dark,
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: nunito(26, 700),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    initialDateTime:
                        DateTime(now.year, now.month, now.day, _hour, _minute),
                    onDateTimeChanged: (t) => setState(() {
                      _hour = t.hour;
                      _minute = t.minute;
                    }),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // The title, time and Save stay put; the options scroll between
            // them when the phone is too short to show everything.
            Flexible(
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: _sides,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Repeat', style: nunito(15, 700, color: Palette.muted)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var d = 1; d <= 7; d++)
                            _DayChip(
                              label: dayLetter(d),
                              selected: _days.contains(d),
                              onTap: () => setState(() =>
                                  _days.contains(d) ? _days.remove(d) : _days.add(d)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('Snooze length: $_snooze min  (2 snoozes)',
                          style: nunito(15, 700, color: Palette.muted)),
                      Slider(
                        value: _snooze.toDouble(),
                        min: minSnoozeMinutes.toDouble(),
                        max: maxSnoozeMinutes.toDouble(),
                        divisions: maxSnoozeMinutes - minSnoozeMinutes,
                        label: '$_snooze min',
                        onChanged: (v) => setState(() => _snooze = v.round()),
                      ),
                      Text('Sound', style: nunito(15, 700, color: Palette.muted)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in AlarmSound.values)
                            ChoiceChip(
                              label: Text(s.label),
                              selected: _sound == s,
                              onSelected: (_) => setState(() => _sound = s),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('Walk length (${_length.metres.toInt()} m to stop the alarm)',
                          style: nunito(15, 700, color: Palette.muted)),
                      const SizedBox(height: 8),
                      SegmentedButton<WalkLength>(
                        showSelectedIcon: false,
                        segments: [
                          for (final l in WalkLength.values)
                            ButtonSegment(
                                value: l, label: Text('${l.label} ${l.metres.toInt()} m')),
                        ],
                        selected: {_length},
                        onSelectionChanged: (v) => setState(() => _length = v.first),
                      ),
                      const SizedBox(height: 16),
                      Text('Where to walk',
                          style: nunito(15, 700, color: Palette.muted)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in Scene.values)
                            ChoiceChip(
                              avatar: s.ready && !Wardrobe.canWalk(s)
                                  ? const Icon(Icons.lock_rounded, size: 18)
                                  : null,
                              label: Text(!s.ready
                                  ? '${s.label} (soon)'
                                  : Wardrobe.canWalk(s)
                                      ? s.label
                                      : '${s.label} (needs ${s.needs!.label})'),
                              selected: _walk == s.name,
                              onSelected: s.ready && Wardrobe.canWalk(s)
                                  ? (_) => setState(() => _walk = s.name)
                                  : null,
                            ),
                          ChoiceChip(
                            label: const Text('Random'),
                            selected: _walk == Stage.random,
                            onSelected: (_) => setState(() => _walk = Stage.random),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: _sides,
              child: FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: Palette.orange,
                  foregroundColor: Palette.cream,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: Text('Save', style: nunito(19, 800)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 26,
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? Palette.orange : Colors.transparent,
          border: Border.all(
              color: selected ? Palette.orange : Palette.taupe, width: 2),
        ),
        child: Text(label, style: nunito(16, 800)),
      ),
    );
  }
}
