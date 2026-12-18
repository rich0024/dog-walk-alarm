import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../game/course.dart';
import '../game/obstacles.dart';
import '../game/walk_game.dart';
import '../platform/preview_orientation.dart';
import '../services/alarm_scope.dart';
import '../theme.dart';
import '../widgets/pill_button.dart';
import 'format.dart';

/// The landscape walk. Finishing 10 m turns the alarm off; after that, or
/// straight away for a [practice] walk, it carries on as the endless walk.
class WalkScreen extends StatefulWidget {
  const WalkScreen({super.key, this.practice = false, this.game});

  final bool practice;

  /// Injected in tests.
  final WalkGame? game;

  @override
  State<WalkScreen> createState() => _WalkScreenState();
}

class _WalkScreenState extends State<WalkScreen> {
  late final WalkGame _game =
      widget.game ?? WalkGame(music: widget.practice, endless: widget.practice);
  WalkStatus _status = WalkStatus.playing;
  bool _showPanel = false;
  Timer? _panelTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    previewOrientation(landscape: true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _game.status.addListener(_onStatus);
    _game.endless.addListener(_onEndless);
  }

  void _onEndless() => setState(() {});

  /// No alarm left to turn off: free to leave at any time.
  bool get _free => widget.practice || _game.endless.value;

  @override
  void dispose() {
    _panelTimer?.cancel();
    _game.status.removeListener(_onStatus);
    _game.endless.removeListener(_onEndless);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    previewOrientation(landscape: false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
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
              _game.endless.value
                  ? _EndlessFailPanel(
                      game: _game,
                      onRetry: _game.restart,
                      onRetryPart: _game.canRetryPart ? _game.retryPart : null,
                      onDone: _done,
                    )
                  : _FailPanel(
                      meters: _game.progress.value,
                      practice: widget.practice,
                      onRetry: _game.restart,
                    ),
            if (_showPanel && _status == WalkStatus.won)
              _WinPanel(
                practice: widget.practice,
                onDone: _done,
                onKeepWalking: _game.keepWalking,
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
                      practice ? 'Walk' : clock(DateTime.now()),
                      style: nunito(17, 800),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ValueListenableBuilder<bool>(
                  valueListenable: game.endless,
                  builder: (_, endless, _) => endless
                      ? _ScorePill(game: game)
                      : FractionallySizedBox(
                          widthFactor: 0.62,
                          child: ValueListenableBuilder<double>(
                            valueListenable: game.progress,
                            builder: (_, m, _) => _DistanceBar(meters: m),
                          ),
                        ),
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

/// "23.4 m · Best 41.0 m" during the endless walk, or "NEW BEST!" once
/// the saved best is beaten.
class _ScorePill extends StatelessWidget {
  const _ScorePill({required this.game});

  final WalkGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: game.distance,
      builder: (_, m, _) {
        final best = game.best.value;
        final beaten = !game.retried && best > 0 && m > best;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xE6F1E8D8),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${m.toStringAsFixed(1)} m',
                style: nunito(22, 800, color: Palette.navy),
              ),
              const SizedBox(width: 16),
              Text(
                game.retried
                    ? 'Retry walk'
                    : beaten
                    ? 'NEW BEST!'
                    : best > 0
                    ? 'Best ${best.toStringAsFixed(1)} m'
                    : 'First walk',
                style: nunito(
                  17,
                  800,
                  color: beaten ? Palette.orange : const Color(0xFF8A6A55),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DistanceBar extends StatelessWidget {
  const _DistanceBar({required this.meters});

  final double meters;

  @override
  Widget build(BuildContext context) {
    final f = (meters / Course.meters).clamp(0.0, 1.0);
    return Column(
      children: [
        Text(
          '${meters.toStringAsFixed(1)} m / ${Course.meters.toInt()} m',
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

/// Left/right on the left thumb, jump on the right thumb. Hold jump and
/// drag back to charge a big jump; let go to leap.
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
            _JumpButton(game: game),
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

class _JumpButton extends StatefulWidget {
  const _JumpButton({required this.game});

  final WalkGame game;

  @override
  State<_JumpButton> createState() => _JumpButtonState();
}

class _JumpButtonState extends State<_JumpButton> {
  Offset? _start;

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Semantics(
      button: true,
      label: 'Jump. Hold and pull back for a big jump.',
      child: Listener(
        onPointerDown: (e) {
          setState(() => _start = e.position);
          g.jumpDown();
        },
        onPointerMove: (e) {
          final s = _start;
          if (s == null) return;
          // "Back" is away from where the dog is facing, plus downwards.
          final d = e.position - s;
          final back = -d.dx * g.dog.facing;
          g.jumpPull(
            back > 0
                ? (Offset(back, d.dy.clamp(0, 999))).distance
                : d.dy.clamp(0, 999).toDouble(),
          );
        },
        onPointerUp: (_) {
          setState(() => _start = null);
          g.jumpUp();
        },
        onPointerCancel: (_) {
          setState(() => _start = null);
          g.jumpCancel();
        },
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
                  'assets/images/ui/components/btn_jump_${_start != null ? 'pressed' : 'idle'}.png',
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

class _FailPanel extends StatelessWidget {
  const _FailPanel({
    required this.meters,
    required this.practice,
    required this.onRetry,
  });

  final double meters;
  final bool practice;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Wet paws!', style: nunito(34, 800)),
          const SizedBox(height: 8),
          Text(
            'You made it ${meters.toStringAsFixed(1)} m of 10 m',
            style: nunito(17, 700),
          ),
          if (!practice) ...[
            const SizedBox(height: 4),
            Text(
              'The alarm is still ringing.',
              style: nunito(15, 600, color: Palette.muted),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: 210,
            child: PillButton(
              label: 'Try again',
              icon: 'icon_paw',
              height: 54,
              onPressed: onRetry,
            ),
          ),
        ],
      ),
    );
  }
}

/// The end of an endless walk: what happened, how far, and the best so far.
class _EndlessFailPanel extends StatelessWidget {
  const _EndlessFailPanel({
    required this.game,
    required this.onRetry,
    required this.onRetryPart,
    required this.onDone,
  });

  final WalkGame game;
  final VoidCallback onRetry;

  /// Replays just the stretch that was missed; null when there isn't one.
  final VoidCallback? onRetryPart;
  final VoidCallback onDone;

  static String title(Oops? o) => switch (o) {
    Oops.spooked => 'You spooked the groundhog',
    Oops.pinecone => 'Bonk! A pinecone',
    Oops.frog => 'Boing! A frog hopped on',
    Oops.wet || null => 'Wet paws!',
  };

  static String line(Oops? o) => switch (o) {
    Oops.spooked => 'Sneak past while it looks away.',
    Oops.pinecone => 'Hop over them as they roll by.',
    Oops.frog => 'Jump while the frog sits still.',
    Oops.wet || null => 'Keep those paws dry.',
  };

  @override
  Widget build(BuildContext context) {
    final m = game.distance.value;
    final retryPart = onRetryPart;
    return _Panel(
      width: 470,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title(game.oops),
            textAlign: TextAlign.center,
            style: nunito(27, 800),
          ),
          const SizedBox(height: 2),
          Text(
            line(game.oops),
            textAlign: TextAlign.center,
            style: nunito(15, 600, color: Palette.muted),
          ),
          const SizedBox(height: 10),
          Text(
            game.retried
                ? 'You walked ${m.toStringAsFixed(1)} m  ·  retries don\'t count'
                : game.newBest
                ? 'You walked ${m.toStringAsFixed(1)} m  ·  new best!'
                : 'You walked ${m.toStringAsFixed(1)} m  ·  '
                      'best ${game.best.value.toStringAsFixed(1)} m',
            textAlign: TextAlign.center,
            style: nunito(
              17,
              800,
              color: game.newBest ? Palette.orange : Palette.cream,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 110,
                child: PillButton(
                  primary: false,
                  label: 'Done',
                  height: 48,
                  onPressed: onDone,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: retryPart == null ? 170 : 140,
                child: PillButton(
                  primary: retryPart == null,
                  label: retryPart == null ? 'Walk again' : 'Start over',
                  icon: retryPart == null ? 'icon_paw' : null,
                  height: 48,
                  onPressed: onRetry,
                ),
              ),
              if (retryPart != null) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 150,
                  child: PillButton(
                    label: 'Try this part',
                    height: 48,
                    onPressed: retryPart,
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

const _shadow = [Shadow(color: Color(0xAA24232A), blurRadius: 14)];

class _WinPanel extends StatelessWidget {
  const _WinPanel({
    required this.practice,
    required this.onDone,
    required this.onKeepWalking,
  });

  final bool practice;
  final VoidCallback onDone;
  final VoidCallback onKeepWalking;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: const Alignment(0, -0.55),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/ui/icons/icon_sun.png',
            width: 58,
            color: Palette.orange,
          ),
          const SizedBox(height: 6),
          Text(
            practice ? 'Nice walk!' : 'Good morning!',
            style: nunito(52, 800).copyWith(shadows: _shadow),
          ),
          Text(
            practice ? '10 m walked  ·  practice' : '10 m walked  ·  alarm off',
            style: nunito(19, 700).copyWith(shadows: _shadow),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 150,
                child: PillButton(
                  primary: false,
                  label: 'Done',
                  icon: 'icon_check',
                  height: 50,
                  onPressed: onDone,
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 200,
                child: PillButton(
                  label: 'Keep walking',
                  icon: 'icon_paw',
                  height: 50,
                  onPressed: onKeepWalking,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
