import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'package:flame/events.dart';

import '../audio_ext.dart';
import 'anim_atlas.dart';
import 'course.dart';
import 'dog.dart';
import 'scenery.dart';

enum WalkStatus { playing, failed, won }

/// The 10 m walk. Controls come from the Flutter buttons drawn over it
/// ([leftHeld], [rightHeld], [jumpDown]/[jumpPull]/[jumpUp]) or the keyboard.
class WalkGame extends FlameGame with KeyboardEvents implements CameraInfo {
  WalkGame({this.music = false, this.sound = true});

  /// Play background music (practice walks; a real alarm is loud enough).
  final bool music;
  final bool sound;

  final progress = ValueNotifier<double>(0);
  final status = ValueNotifier<WalkStatus>(WalkStatus.playing);

  /// Big-jump charge, 0..1, or null when the jump button isn't charging.
  final charge = ValueNotifier<double?>(null);

  bool leftHeld = false;
  bool rightHeld = false;

  late final AnimAtlas _atlas;
  late final Dog dog;
  final _puddles = <Puddle>[];
  double _camX = 0;

  // Jump button state.
  bool _jumpHeld = false;
  double _jumpHeldFor = 0;
  double _pull = 0;
  bool _keyboardJump = false;

  double _statusTimer = 0;
  int _lastMarker = 0;
  AudioPlayer? _steps;

  @override
  double get cameraX => _camX;

  @override
  double get viewWidth => size.x / camera.viewfinder.zoom;

  @override
  Future<void> onLoad() async {
    _atlas = await AnimAtlas.load();
    camera.viewfinder.anchor = Anchor.topLeft;
    _fitCamera();

    world.add(Backdrop(this));
    world.add(Twinkles(this, _atlas));
    final ripple = await _atlas.animation('ripple');
    for (final (m, kind) in Course.puddles) {
      final p = Puddle(kind, Course.startX + m * Course.ppm, ripple);
      _puddles.add(p);
      world.add(p);
    }
    for (var m = 1; m < Course.meters; m++) {
      world.add(MarkerPost(m, Course.startX + m * Course.ppm));
    }
    world.add(FinishLantern(Course.finishX + 60));
    dog = Dog(_atlas);
    await world.add(dog);
    world.add(Foreground(this));

    if (sound) {
      await FlameAudio.audioCache.loadAll([
        for (final s in _sfx) 'sfx/$s.$audioExt',
      ]);
      _steps = await FlameAudio.loop('sfx/sfx_paw_steps.$audioExt', volume: 0);
      if (music) {
        FlameAudio.bgm.play('music/music_game_loop.$audioExt', volume: 0.35);
      }
    }
  }

  static const _sfx = [
    'sfx_jump_small', 'sfx_jump_big', 'sfx_charge', 'sfx_land', 'sfx_splash',
    'sfx_whimper', 'sfx_shake', 'sfx_happy_yips', 'sfx_win_jingle',
    'sfx_marker_chime', 'sfx_paw_steps',
  ];

  void _play(String name, {double volume = 0.8}) {
    if (sound) FlameAudio.play('sfx/$name.$audioExt', volume: volume);
  }

  @override
  void onRemove() {
    _steps?.dispose();
    if (music) FlameAudio.bgm.stop();
    super.onRemove();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) _fitCamera();
  }

  void _fitCamera() {
    if (size.y <= 0) return;
    camera.viewfinder.zoom = size.y / Course.frameHeight;
  }

  // ---- Input ---------------------------------------------------------------

  void jumpDown() {
    if (status.value != WalkStatus.playing) return;
    _jumpHeld = true;
    _jumpHeldFor = 0;
    _pull = 0;
  }

  /// [pull] is how far the thumb has been dragged back, in logical pixels.
  void jumpPull(double pull) => _pull = math.max(0, pull);

  void jumpUp() {
    if (!_jumpHeld) return;
    _jumpHeld = false;
    final p = charge.value;
    charge.value = null;
    dog.aimPower = null;
    if (status.value != WalkStatus.playing || !dog.grounded) return;
    if (dog.state == DogState.fail || dog.state == DogState.win) return;
    if (p != null) {
      final dir = dog.facing;
      dog.launch(
        up: Course.bigJumpUpMin + Course.bigJumpUpExtra * p,
        forward: (Course.bigJumpForwardMin + Course.bigJumpForwardExtra * p) *
            dir,
        big: true,
      );
      _play('sfx_jump_big');
    } else {
      final dir = rightHeld ? 1 : (leftHeld ? -1 : 0);
      if (dir != 0) dog.facing = dir;
      dog.launch(
        up: Course.smallJumpUp,
        forward: Course.smallJumpForward * dir,
        big: false,
      );
      _play('sfx_jump_small');
    }
  }

  void jumpCancel() {
    _jumpHeld = false;
    charge.value = null;
    dog.aimPower = null;
  }

  @override
  KeyEventResult onKeyEvent(
      KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    leftHeld = keysPressed.contains(LogicalKeyboardKey.arrowLeft) ||
        keysPressed.contains(LogicalKeyboardKey.keyA);
    rightHeld = keysPressed.contains(LogicalKeyboardKey.arrowRight) ||
        keysPressed.contains(LogicalKeyboardKey.keyD);
    final space = keysPressed.contains(LogicalKeyboardKey.space) ||
        keysPressed.contains(LogicalKeyboardKey.arrowUp);
    if (space && !_jumpHeld) {
      _keyboardJump = true;
      jumpDown();
    } else if (!space && _jumpHeld && _keyboardJump) {
      _keyboardJump = false;
      jumpUp();
    }
    return KeyEventResult.handled;
  }

  // ---- Rules ---------------------------------------------------------------

  void restart() {
    dog.reset();
    _play('sfx_shake');
    status.value = WalkStatus.playing;
    progress.value = 0;
    _lastMarker = 0;
    _statusTimer = 0;
    jumpCancel();
  }

  @override
  void update(double dt) {
    dt = math.min(dt, 1 / 20);
    super.update(dt);
    if (!isLoaded || !dog.isLoaded) return;
    switch (status.value) {
      case WalkStatus.playing:
        _updatePlaying(dt);
      case WalkStatus.failed || WalkStatus.won:
        _statusTimer += dt;
    }
    _updateCamera(dt);
    _steps?.setVolume(
        dog.state == DogState.walk && status.value == WalkStatus.playing
            ? 0.45
            : 0);
  }

  void _updatePlaying(double dt) {
    final d = dog;

    // Charging a big jump.
    if (_jumpHeld && d.grounded) {
      _jumpHeldFor += dt;
      final charging = _jumpHeldFor >= Course.chargeDelay || _pull > 12;
      if (charging) {
        if (charge.value == null) _play('sfx_charge', volume: 0.5);
        final fromPull = _pull / Course.fullPull;
        // Keyboard can't pull back, so holding longer charges instead.
        final fromHold = _keyboardJump ? (_jumpHeldFor - 0.18) / 0.9 : 0.0;
        final p = (0.2 + math.max(fromPull, fromHold)).clamp(0.0, 1.0);
        charge.value = p;
        d.aimPower = p;
        if (d.state != DogState.charge) {
          d.state = DogState.charge;
          d.play('charge');
        }
      }
    }

    if (!d.grounded) {
      if (d.updateAir(dt)) {
        _play('sfx_land', volume: 0.6);
        _dust();
        d.state = DogState.idle;
        if (_inPuddle()) return _fail();
      }
    } else if (d.state == DogState.shake) {
      if (d.animationDone) d.state = DogState.idle;
    } else if (d.state == DogState.turn) {
      if (d.animationDone) {
        d.state = DogState.idle;
      }
    } else if (d.state != DogState.charge) {
      final dir = rightHeld == leftHeld ? 0 : (rightHeld ? 1 : -1);
      if (dir != 0 && dir != d.facing) {
        d.play(dir < 0 ? 'turn' : 'turn_back');
        d.facing = dir;
        d.state = DogState.turn;
      } else if (dir != 0) {
        d.position.x += dir * Course.walkSpeed * dt;
        if (d.state != DogState.walk) {
          d.state = DogState.walk;
          d.play('walk', restart: false);
        }
      } else {
        d.state = DogState.idle;
      }
      if (_inPuddle()) return _fail();
    } else if (!_jumpHeld) {
      d.state = DogState.idle;
    }

    d.position.x = math.max(d.position.x, Course.backLimitX);
    final m = ((d.position.x - Course.startX) / Course.ppm)
        .clamp(0.0, Course.meters);
    progress.value = m;
    if (m.floor() > _lastMarker && m < Course.meters) {
      _lastMarker = m.floor();
      _play('sfx_marker_chime', volume: 0.5);
    }
    if (d.position.x >= Course.finishX && d.grounded) _win();
  }

  bool _inPuddle() {
    final x = dog.position.x;
    for (final p in _puddles) {
      if (x + Course.pawHalfWidth > p.wetLeft &&
          x - Course.pawHalfWidth < p.wetRight) {
        return true;
      }
    }
    return false;
  }

  void _fail() {
    jumpCancel();
    status.value = WalkStatus.failed;
    _statusTimer = 0;
    dog.state = DogState.fail;
    dog.play('fail');
    final splash = _atlas.info['splash']!;
    _atlas.animation('splash').then((a) => world.add(OneShotEffect(
        a,
        Vector2(dog.position.x + 20 * dog.facing, Course.groundY + 14),
        Vector2(splash.frameW, splash.frameH) * 0.9)));
    _play('sfx_splash');
    Future.delayed(const Duration(milliseconds: 350), () {
      if (status.value == WalkStatus.failed) _play('sfx_whimper', volume: 0.6);
    });
  }

  void _win() {
    jumpCancel();
    status.value = WalkStatus.won;
    progress.value = Course.meters;
    _statusTimer = 0;
    dog.state = DogState.win;
    dog.facing = 1;
    dog.play('win');
    _play('sfx_happy_yips');
    _play('sfx_win_jingle', volume: 0.7);
  }

  void _dust() {
    final info = _atlas.info['dust']!;
    _atlas.animation('dust').then((a) => world.add(OneShotEffect(
        a,
        Vector2(dog.position.x, Course.groundY + 10),
        Vector2(info.frameW, info.frameH) * 0.8)));
  }

  void _updateCamera(double dt) {
    final w = viewWidth;
    final target = (dog.position.x - w * 0.36)
        .clamp(0.0, math.max(0.0, Course.finishX + 520 - w));
    // Ease towards the target so jumps don't jerk the view.
    _camX += (target - _camX) * math.min(1, dt * 6);
    camera.viewfinder.position = Vector2(_camX, 0);
  }

  /// Seconds since the walk failed or was won, for timing the overlays.
  double get statusTime => _statusTimer;
}
