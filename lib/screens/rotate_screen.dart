import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/dog_sprite.dart';
import '../widgets/pill_button.dart';
import '../widgets/scene_background.dart';
import 'walk_screen.dart';

/// "Turn your phone sideways": hands off from the portrait alarm screens to
/// the landscape walk. Moves on by itself once the phone is turned, or with
/// the button if rotation is locked.
class RotateScreen extends StatefulWidget {
  const RotateScreen({super.key, this.practice = false});

  /// A practice walk from the alarm list: nothing is turned off at the end.
  final bool practice;

  @override
  State<RotateScreen> createState() => _RotateScreenState();
}

class _RotateScreenState extends State<RotateScreen> {
  bool _left = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    if (!_left) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }
    super.dispose();
  }

  void _go() {
    if (_left) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => WalkScreen(practice: widget.practice),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.width > size.height) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _go());
    }
    return Scaffold(
      body: SceneBackground(
        dog: const DogSprite('walk', height: 400),
        dogHeight: 400,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                const Spacer(flex: 2),
                const _RotateIcon(),
                const SizedBox(height: 40),
                Text('Turn your phone sideways',
                    textAlign: TextAlign.center, style: nunito(27, 800)),
                const SizedBox(height: 8),
                Text('Walk 10 m and avoid the puddles',
                    textAlign: TextAlign.center, style: nunito(18, 600)),
                const Spacer(flex: 3),
                PillButton(
                  label: 'Start walk',
                  icon: 'icon_paw',
                  height: 56,
                  onPressed: _go,
                ),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RotateIcon extends StatefulWidget {
  const _RotateIcon();

  @override
  State<_RotateIcon> createState() => _RotateIconState();
}

class _RotateIconState extends State<_RotateIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (_, _) {
        final t = Curves.easeInOut.transform((_a.value * 1.6).clamp(0, 1));
        return Transform.rotate(
          angle: -t * 1.5708,
          child: Container(
            width: 78,
            height: 132,
            decoration: BoxDecoration(
              border: Border.all(color: Palette.cream, width: 5),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        );
      },
    );
  }
}
