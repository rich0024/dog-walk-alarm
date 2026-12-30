import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../game/dog_lines.dart';
import '../game/obstacles.dart';
import '../game/stages.dart';
import '../game/wardrobe.dart';
import '../game/walk_game.dart';
import '../platform/preview_orientation.dart';
import '../services/alarm_scope.dart';
import '../theme.dart';
import '../widgets/pill_button.dart';
import '../widgets/stars.dart';
import '../services/ring_log.dart';
import 'format.dart';

/// The landscape walk through one [stage]. With the alarm ringing
/// ([practice] false), finishing it turns the alarm off.
class WalkScreen extends StatefulWidget {
  const WalkScreen({
    super.key,
    required this.stage,
    this.practice = false,
    this.game,
  });

  final Stage stage;
  final bool practice;

  /// Injected in tests.
  final WalkGame? game;

  @override
  State<WalkScreen> createState() => _WalkScreenState();
}

class _WalkScreenState extends State<WalkScreen> {
  late final WalkGame _game =
      widget.game ??
      WalkGame(
        music: widget.practice,
        alarm: !widget.practice,
        stage: widget.stage,
      );
  WalkStatus _status = WalkStatus.playing;
  bool _showPanel = false;
  Timer? _panelTimer;

  /// Walks on screen. "Next stage" swaps one walk for another, and the old
  /// one is disposed after the new one starts: only the last one to go
  /// turns the phone back upright.
  static int _open = 0;

  @override
  void initState() {
    super.initState();
    RingLog.add('walk screen opened');
    _open++;
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    previewOrientation(landscape: true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _game.status.addListener(_onStatus);
  }

  /// No alarm to turn off: free to leave at any time.
  bool get _free => widget.practice;

  @override
  void dispose() {
    _panelTimer?.cancel();
    _game.status.removeListener(_onStatus);
    if (--_open == 0) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      previewOrientation(landscape: false);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  void _onStatus() {
    final s = _game.status.value;
    setState(() {
      _status = s;
      _showPanel = false;
    });
    _panelTimer?.cancel();
    if (s == WalkStatus.playing) return;
    if (s == WalkStatus.won && !widget.practice) {
      AlarmScope.read(context).completeWalk();
    }
    _panelTimer = Timer(
      Duration(milliseconds: s == WalkStatus.won ? 1100 : 1300),
      () => setState(() => _showPanel = true),
    );
  }

  void _done() => Navigator.of(context).popUntil((r) => r.isFirst);

  /// Back to the stage list this walk was picked from.
  void _back() => Navigator.of(context).pop();

  void _next() {
    final n = widget.stage.next;
    if (n == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => WalkScreen(stage: n, practice: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _free || _status == WalkStatus.won,
      child: Scaffold(
        backgroundColor: Palette.navy,
        body: Stack(
          fit: StackFit.expand,
          children: [
            GameWidget(game: _game, autofocus: true),
            if (_status == WalkStatus.playing) ...[
              _TopBar(game: _game, practice: widget.practice),
              _Controls(game: _game),
            ],
            if (_showPanel && _status == WalkStatus.failed)
              _FailPanel(
                game: _game,
                practice: widget.practice,
                onRetry: _game.restart,
              ),
            if (_showPanel && _status == WalkStatus.won)
              _WinPanel(
                game: _game,
                practice: widget.practice,
                onDone: widget.practice ? _back : _done,
                onRetry: _game.restart,
                onNext: widget.practice && widget.stage.next != null
                    ? _next
                    : null,
              ),
            if (_free && _status != WalkStatus.won)
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  // Inset so rounded screen corners never clip it.
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 10, 26, 0),
                    child: IconButton(
                      tooltip: 'Close',
                      onPressed: _done,
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0x8024232A),
                        fixedSize: const Size(46, 46),
                      ),
                      icon: const Icon(Icons.close, color: Palette.cream),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.game, required this.practice});

  final WalkGame game;
  final bool practice;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        // Extra room at the sides keeps clear of rounded screen corners,
        // which SafeArea doesn't know about.
        padding: const EdgeInsets.fromLTRB(32, 12, 32, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/ui/icons/icon_bell.png',
                    width: 22,
                    color: Palette.cream,
                  ),
                  const SizedBox(width: 8),
                  StreamBuilder<void>(
                    stream: Stream.periodic(const Duration(seconds: 10)),
                    builder: (_, _) => Text(
                      practice
                          ? 'Stage ${game.stage.number}'
                          : clock(DateTime.now()),
                      style: nunito(17, 800),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    FractionallySizedBox(
                      widthFactor: 0.62,
                      child: ValueListenableBuilder<double>(
                        valueListenable: game.progress,
                        builder: (_, m, _) =>
                            _DistanceBar(meters: m, of: game.stage.metres),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _TimePill(game: game),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 120),
          ],
        ),
      ),
    );
  }
}

/// "0:23.4 · Best 0:19.8" while walking.
class _TimePill extends StatelessWidget {
  const _TimePill({required this.game});

  final WalkGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: game.elapsed,
      builder: (_, t, _) {
        final best = game.best.value;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xE6F1E8D8),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(walkTime(t), style: nunito(19, 800, color: Palette.navy)),
              const SizedBox(width: 14),
              Text(
                best == null ? 'First walk' : 'Best ${walkTime(best)}',
                style: nunito(15, 800, color: const Color(0xFF8A6A55)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DistanceBar extends StatelessWidget {
  const _DistanceBar({required this.meters, required this.of});

  final double meters;
  final double of;

  @override
  Widget build(BuildContext context) {
    final f = (meters / of).clamp(0.0, 1.0);
    return Column(
      children: [
        Text(
          '${meters.toStringAsFixed(1)} m / ${of.toInt()} m',
          style: nunito(14, 800),
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (_, box) {
            final w = box.maxWidth;
            return SizedBox(
              height: 26,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 7,
                    height: 12,
                    child: Image.asset(
                      'assets/images/ui/components/distance_track.png',
                      fit: BoxFit.fill,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 7,
                    height: 12,
                    width: w * f,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.centerLeft,
                        maxWidth: w,
                        minWidth: w,
                        child: Image.asset(
                          'assets/images/ui/components/distance_fill.png',
                          fit: BoxFit.fill,
                          width: w,
                          height: 12,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * f - 13,
                    top: 0,
                    width: 26,
                    height: 26,
                    child: Image.asset(
                      'assets/images/ui/icons/icon_paw.png',
                      color: Palette.orange,
                    ),
                  ),
                  Positioned(
                    right: -30,
                    top: 0,
                    width: 24,
                    height: 24,
                    child: Image.asset(
                      'assets/images/ui/icons/icon_check.png',
                      color: Palette.orange,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Left/right on the left thumb; jump and super jump on the right thumb.
/// Tap jump for a hop. Hold super jump to charge a leap and let go to jump.
class _Controls extends StatelessWidget {
  const _Controls({required this.game});

  final WalkGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _HoldButton(
              image: 'btn_left',
              size: 84,
              label: 'Walk left',
              onChanged: (v) => game.leftHeld = v,
            ),
            const SizedBox(width: 22),
            _HoldButton(
              image: 'btn_right',
              size: 84,
              label: 'Walk right',
              onChanged: (v) => game.rightHeld = v,
            ),
            const Spacer(),
            _SuperJumpButton(game: game),
            const SizedBox(width: 14),
            Padding(
              padding: const EdgeInsets.only(bottom: 52),
              child: _HoldButton(
                image: 'btn_jump',
                size: 92,
                label: 'Jump',
                onChanged: (v) {
                  if (v) game.jump();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoldButton extends StatefulWidget {
  const _HoldButton({
    required this.image,
    required this.size,
    required this.label,
    required this.onChanged,
  });

  final String image;
  final double size;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down == v) return;
    setState(() => _down = v);
    widget.onChanged(v);
  }

  @override
  void dispose() {
    // Hidden while held (the end panel replaces the controls): let go.
    if (_down) widget.onChanged(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: Image.asset(
          'assets/images/ui/components/${widget.image}_${_down ? 'pressed' : 'idle'}.png',
          width: widget.size,
          height: widget.size,
        ),
      ),
    );
  }
}

/// Hold to charge a super jump (the ring fills slowly, waits a moment when
/// full, then starts over); let go to leap.
class _SuperJumpButton extends StatefulWidget {
  const _SuperJumpButton({required this.game});

  final WalkGame game;

  @override
  State<_SuperJumpButton> createState() => _SuperJumpButtonState();
}

class _SuperJumpButtonState extends State<_SuperJumpButton> {
  bool _down = false;

  void _set(bool v, {bool cancel = false}) {
    if (_down == v) return;
    setState(() => _down = v);
    final g = widget.game;
    if (v) {
      g.superDown();
    } else if (cancel) {
      g.superCancel();
    } else {
      g.superUp();
    }
  }

  @override
  void dispose() {
    // Hidden while held (the end panel replaces the controls): let go.
    if (_down) widget.game.superCancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Semantics(
      button: true,
      label: 'Super jump. Hold to charge, let go to leap.',
      child: Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false, cancel: true),
        child: SizedBox(
          width: 124,
          height: 124,
          child: ValueListenableBuilder<double?>(
            valueListenable: g.charge,
            builder: (_, c, _) => Stack(
              alignment: Alignment.center,
              children: [
                if (c != null) ...[
                  Image.asset(
                    'assets/images/ui/components/power_ring_track.png',
                    width: 124,
                  ),
                  Image.asset(
                    'assets/images/ui/components/power_ring_0${(c * 8).round().clamp(0, 8)}.png',
                    width: 124,
                  ),
                ],
                Image.asset(
                  'assets/images/ui/components/btn_super_${_down ? 'pressed' : 'idle'}.png',
                  width: 100,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.width = 380});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: Container(
        width: width,
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
        decoration: BoxDecoration(
          color: Palette.card,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0x33F1E8D8)),
        ),
        child: child,
      ),
    );
  }
}

/// What went wrong. Any slip means the stage starts over.
class _FailPanel extends StatelessWidget {
  const _FailPanel({
    required this.game,
    required this.practice,
    required this.onRetry,
  });

  final WalkGame game;
  final bool practice;
  final VoidCallback onRetry;

  static String title(Scene scene, Oops? o) => switch ((scene, o)) {
    (Scene.harvestOrchard, Oops.spooked) => 'You startled the crow',
    (Scene.harvestOrchard, Oops.pinecone) => 'Bonk! An apple',
    (Scene.harvestOrchard, Oops.frog) => 'Oops! A bunny hopped by',
    (Scene.christmasTown, Oops.spooked) => 'You woke the cat',
    (Scene.christmasTown, Oops.pinecone) => 'Bonk! An ornament',
    (Scene.christmasTown, Oops.frog) => 'Oops! A robin hopped by',
    (Scene.cottageGarden, Oops.spooked) => 'You woke the cat',
    (Scene.cottageGarden, Oops.pinecone) => 'Bonk! A ball of yarn',
    (Scene.lighthouseCove, Oops.spooked) => 'You woke the seal',
    (Scene.lighthouseCove, Oops.pinecone) => 'Bonk! A beach ball',
    (Scene.lighthouseCove, Oops.frog) => 'Oops! A crab hopped by',
    (_, Oops.ducks) => 'You startled the ducklings',
    (_, Oops.spooked) => 'You spooked the groundhog',
    (_, Oops.pinecone) => 'Bonk! A pinecone',
    (_, Oops.frog) => 'Boing! A frog hopped on',
    (_, Oops.wet || null) => 'Wet paws!',
  };

  static String line(Scene scene, Oops? o) => switch ((scene, o)) {
    (Scene.harvestOrchard, Oops.spooked) => 'Sneak past while it pecks.',
    (Scene.harvestOrchard, Oops.pinecone) => 'Hop over them as they roll by.',
    (Scene.harvestOrchard, Oops.frog) => 'Jump while the bunny sits still.',
    (Scene.christmasTown, Oops.spooked) => 'Tiptoe past while it naps.',
    (Scene.christmasTown, Oops.frog) => 'Jump while the robin sits still.',
    (Scene.cottageGarden, Oops.spooked) => 'Tiptoe past while it naps.',
    (Scene.lighthouseCove, Oops.spooked) => 'Tiptoe past while it snoozes.',
    (Scene.lighthouseCove, Oops.frog) => 'Jump while the crab sits still.',
    (_, Oops.ducks) => 'Sit and wait for the ducks to cross.',
    (_, Oops.spooked) => 'Sneak past while it looks away.',
    (_, Oops.pinecone) => 'Hop over them as they roll by.',
    (_, Oops.frog) => 'Jump while the frog sits still.',
    (_, Oops.wet || null) => 'Keep those paws dry.',
  };

  @override
  Widget build(BuildContext context) {
    final m = game.progress.value;
    return _Panel(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title(game.stage.scene, game.oops),
            textAlign: TextAlign.center,
            style: nunito(28, 800),
          ),
          const SizedBox(height: 2),
          Text(
            line(game.stage.scene, game.oops),
            textAlign: TextAlign.center,
            style: nunito(15, 600, color: Palette.muted),
          ),
          const SizedBox(height: 8),
          Text(
            'You made it ${m.toStringAsFixed(1)} m of '
            '${game.stage.metres.toInt()} m',
            style: nunito(17, 700),
          ),
          if (!practice) ...[
            const SizedBox(height: 4),
            Text(
              'The alarm is still ringing.',
              style: nunito(15, 600, color: Palette.muted),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: 210,
            child: PillButton(
              label: 'Start over',
              icon: 'icon_paw',
              height: 52,
              onPressed: onRetry,
            ),
          ),
        ],
      ),
    );
  }
}

const _shadow = [Shadow(color: Color(0xAA24232A), blurRadius: 14)];

/// Stars, the time, and what to do next.
class _WinPanel extends StatelessWidget {
  const _WinPanel({
    required this.game,
    required this.practice,
    required this.onDone,
    required this.onRetry,
    this.onNext,
  });

  final WalkGame game;
  final bool practice;
  final VoidCallback onDone;
  final VoidCallback onRetry;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final t = game.elapsed.value;
    final best = game.best.value;
    return Align(
      alignment: const Alignment(0, -0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stars(count: game.stars, size: 50),
          const SizedBox(height: 4),
          Text(
            practice ? 'Nice walk!' : 'Good morning!',
            style: nunito(48, 800).copyWith(shadows: _shadow),
          ),
          Text(
            game.newBest
                ? '${walkTime(t)}  ·  new best!'
                : '${walkTime(t)}  ·  best ${walkTime(best!)}',
            style: nunito(
              20,
              800,
              color: game.newBest ? Palette.orange : Palette.cream,
            ).copyWith(shadows: _shadow),
          ),
          Text(
            game.earned > 0
                ? '+${game.earned} ${game.earned == 1 ? 'star' : 'stars'} for the shop'
                : practice
                ? 'Beat your best stars to earn more for the shop'
                : 'Today\'s ${Wardrobe.alarmDailyMax} alarm stars are in',
            style: nunito(
              16,
              700,
              color: Palette.muted,
            ).copyWith(shadows: _shadow),
          ),
          if (!practice) ...[
            Text(
              DogLines.thanks(seed: t.hashCode),
              style: nunito(17, 700).copyWith(shadows: _shadow),
            ),
            Text(
              'Alarm off',
              style: nunito(
                15,
                700,
                color: Palette.muted,
              ).copyWith(shadows: _shadow),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 140,
                child: PillButton(
                  primary: false,
                  label: 'Done',
                  icon: 'icon_check',
                  height: 50,
                  onPressed: onDone,
                ),
              ),
              if (practice) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 140,
                  child: PillButton(
                    primary: onNext == null,
                    label: 'Again',
                    icon: 'icon_paw',
                    height: 50,
                    onPressed: onRetry,
                  ),
                ),
              ],
              if (onNext != null) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 170,
                  child: PillButton(
                    label: 'Next stage',
                    icon: 'icon_paw',
                    height: 50,
                    onPressed: onNext,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
