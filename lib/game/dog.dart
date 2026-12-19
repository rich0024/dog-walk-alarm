import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import 'anim_atlas.dart';
import 'course.dart';
import 'stages.dart';

enum DogState {
  idle,
  walk,
  turn,
  charge,
  jumpSmall,
  jumpBig,
  fail,
  win,
  shake,

  /// A still pose (sad, sniffing, flopped) after an oops.
  pose,
}

/// The bichon. [position] is the point between its paws on the ground.
class Dog extends PositionComponent {
  Dog(this.atlas) : super(priority: 20);

  final AnimAtlas atlas;

  final _anims = <String, SpriteAnimation>{};
  final _infos = <String, AnimInfo>{};
  late SpriteAnimationTicker _ticker;
  String _current = 'walk';
  late final Image _aimDot;
  Image? _pose;

  DogState state = DogState.idle;

  /// 1 = facing right, -1 = facing left.
  int facing = 1;
  double vx = 0;
  double vy = 0;
  bool get grounded => !_airborne;
  bool _airborne = false;
  double _airTime = 0;
  double _airTotal = 1;

  /// Big-jump power while charging, 0..1. Null when not charging.
  double? aimPower;

  static const _names = [
    'walk',
    'turn',
    'charge',
    'jump_small',
    'jump_big',
    'fail',
    'win',
    'shake',
  ];

  @override
  Future<void> onLoad() async {
    await atlas.preload(_names);
    for (final n in _names) {
      _anims[n] = await atlas.animation(n);
      _infos[n] = atlas.info[n]!;
    }
    _anims['turn_back'] = await atlas.reversed('turn');
    _infos['turn_back'] = atlas.info['turn']!;
    _aimDot = await Flame.images.load('ui/components/aim_dot.png');
    _ticker = _anims['walk']!.createTicker();
    reset();
  }

  void reset() {
    position = Vector2(Course.startX, Course.groundY);
    facing = 1;
    vx = vy = 0;
    _airborne = false;
    aimPower = null;
    play('shake');
    state = DogState.shake;
  }

  void play(String name, {bool restart = true}) {
    if (!restart && _current == name) return;
    _current = name;
    _ticker = _anims[name]!.createTicker();
  }

  bool get animationDone => _ticker.done();

  /// Shows one of the still poses in assets/images/obstacles (dog_sad,
  /// dog_sniff, dog_flop), which face right.
  Future<void> showPose(String name) async {
    _pose = await Flame.images.load(Scene.current.image('obstacles/$name.png'));
    state = DogState.pose;
  }

  /// Steps off an edge: falls with some forward speed.
  void fall(double forward) {
    vy = 0;
    vx = forward;
    _airborne = true;
    _airTime = 0;
    _airTotal = 0.5;
    state = DogState.jumpSmall;
    play('jump_small');
  }

  void launch({
    required double up,
    required double forward,
    required bool big,
  }) {
    vy = -up;
    vx = forward;
    _airborne = true;
    _airTime = 0;
    _airTotal = 2 * up / Course.gravity;
    state = big ? DogState.jumpBig : DogState.jumpSmall;
    play(big ? 'jump_big' : 'jump_small');
  }

  /// Moves through the air. [landAt] gives the surface the paws reach when
  /// falling from `prevY` to `y` at `x`, or null to keep falling. Returns
  /// true on the frame it lands.
  bool updateAir(
    double dt, {
    double? Function(double x, double prevY, double y)? landAt,
  }) {
    if (!_airborne) return false;
    _airTime += dt;
    vy += Course.gravity * dt;
    final prevY = position.y;
    position.x += vx * dt;
    position.y += vy * dt;
    final land = vy > 0
        ? (landAt?.call(position.x, prevY, position.y) ??
              (position.y >= Course.groundY ? Course.groundY : null))
        : null;
    if (land != null) {
      position.y = land;
      _airborne = false;
      vx = vy = 0;
      return true;
    }
    return false;
  }

  /// Stops sideways motion in the air (after bumping into something).
  void stopX() => vx = 0;

  @override
  void update(double dt) {
    if (state == DogState.walk) {
      _ticker.update(dt);
    } else if (state == DogState.idle) {
      // Hold the standing frame.
    } else if (state != DogState.jumpSmall &&
        state != DogState.jumpBig &&
        state != DogState.pose) {
      _ticker.update(dt);
    }
  }

  SpriteAnimationFrame get _frame {
    if (state == DogState.jumpSmall || state == DogState.jumpBig) {
      final frames = _anims[_current]!.frames;
      final i = (_airTime / _airTotal * frames.length).floor().clamp(
        0,
        frames.length - 1,
      );
      return frames[i];
    }
    if (state == DogState.idle) return _anims['walk']!.frames.first;
    return _ticker.currentFrame;
  }

  @override
  void render(Canvas canvas) {
    final pose = _pose;
    if (state == DogState.pose && pose != null) {
      canvas.save();
      if (facing < 0) canvas.scale(-1, 1);
      canvas.drawImage(
        pose,
        Offset(-pose.width / 2, -pose.height + 6.0),
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
      return;
    }
    // Idle shows the walk sheet's standing frame, so size it by that sheet;
    // the jump and shake sheets have larger frames.
    final info = _infos[state == DogState.idle ? 'walk' : _current]!;
    final s = Course.dogScale;
    final w = info.frameW * s, h = info.frameH * s;
    // The turn frames already go from one side to the other.
    final turning = state == DogState.turn;
    final flip = facing < 0 && !turning;
    canvas.save();
    if (flip) canvas.scale(-1, 1);
    _frame.sprite.render(
      canvas,
      position: Vector2(-w / 2, -h + info.baseline * s),
      size: Vector2(w, h),
    );
    canvas.restore();
    final p = aimPower;
    if (p != null) _renderAim(canvas, p);
  }

  /// Dotted arc showing where a big jump at power [p] would go.
  void _renderAim(Canvas canvas, double p) {
    final up = Course.bigJumpUpMin + Course.bigJumpUpExtra * p;
    final fwd =
        (Course.bigJumpForwardMin + Course.bigJumpForwardExtra * p) * facing;
    final total = 2 * up / Course.gravity;
    final paint = Paint()..color = const Color(0xE6F1E8D8);
    for (var i = 1; i <= 9; i++) {
      final t = total * i / 10;
      final x = fwd * t;
      final y = -up * t + Course.gravity * t * t / 2 - 90;
      final r = 17 - i * 0.9;
      canvas.drawImageRect(
        _aimDot,
        const Rect.fromLTWH(0, 0, 16, 16),
        Rect.fromCircle(center: Offset(x, y), radius: math.max(r, 8)),
        paint,
      );
    }
  }
}
