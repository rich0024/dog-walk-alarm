import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'package:flame/events.dart';

import '../audio_ext.dart';
import '../services/best_walk.dart';
import 'anim_atlas.dart';
import 'course.dart';
import 'dog.dart';
import 'endless.dart';
import 'obstacles.dart';
import 'scenery.dart';

enum WalkStatus { playing, failed, won }

/// The walk. With the alarm it is 10 m long; in [endless] mode (practice, or
/// after the alarm walk with "Keep walking") obstacle stretches carry on past
/// the 10 m lantern, getting harder, and the longest walk is saved.
///
/// Controls come from the Flutter buttons drawn over it ([leftHeld],
/// [rightHeld], [jumpDown]/[jumpPull]/[jumpUp]) or the keyboard.
class WalkGame extends FlameGame with KeyboardEvents implements CameraInfo {
  WalkGame({
    this.music = false,
    this.sound = true,
    bool endless = false,
    this.bestStore = const BestWalk(),
    int? seed,
  }) : endless = ValueNotifier(endless),
       _seed = seed ?? DateTime.now().millisecondsSinceEpoch;

  /// Play background music (practice walks; a real alarm is loud enough).
  final bool music;
  final bool sound;
  final BestWalk bestStore;
  int _seed;

  /// Metres walked: where the dog is now, never less than 0.
  final progress = ValueNotifier<double>(0);

  /// The farthest point reached this walk, in metres.
  final distance = ValueNotifier<double>(0);

  /// The longest walk ever, in metres (as saved before this walk ended).
  final best = ValueNotifier<double>(0);

  /// Whether the walk goes on past 10 m.
  final ValueNotifier<bool> endless;

  final status = ValueNotifier<WalkStatus>(WalkStatus.playing);

  /// What ended the walk, when [status] is failed.
  Oops? oops;

  /// Whether the walk that just ended beat the saved best.
  bool newBest = false;

  /// Whether this walk used "Try this part again". Such walks don't count
  /// toward the best.
  bool retried = false;

  /// The stretch the last walk ended on.
  Obstacle? _failedOn;

  /// Big-jump charge, 0..1, or null when the jump button isn't charging.
  final charge = ValueNotifier<double?>(null);

  bool leftHeld = false;
  bool rightHeld = false;

  late final AnimAtlas _atlas;
  late final Dog dog;
  late final ObstacleKit _kit;
  final _obstacles = <Obstacle>[];
  final _endlessParts = <Component>[];
  late EndlessCourse _course;
  int _nextMarker = Course.meters.toInt() + Endless.markerEvery;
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
    _kit = await ObstacleKit.load(await _atlas.animation('ripple'));
    for (final (m, kind) in Course.puddles) {
      final p = PuddleHop(kind, Course.startX + m * Course.ppm)..build(_kit);
      _obstacles.add(p);
      world.addAll(p.parts);
    }
    _course = EndlessCourse(_seed);
    best.value = await bestStore.load();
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
    'sfx_jump_small',
    'sfx_jump_big',
    'sfx_charge',
    'sfx_land',
    'sfx_splash',
    'sfx_whimper',
    'sfx_shake',
    'sfx_happy_yips',
    'sfx_win_jingle',
    'sfx_marker_chime',
    'sfx_paw_steps',
    'sfx_ui_tap',
  ];

  void _play(String name, {double volume = 0.8}) {
    if (sound) FlameAudio.play('sfx/$name.$audioExt', volume: volume);
  }

  @override
  void onRemove() {
    _saveBest();
    _steps?.dispose();
    if (music) FlameAudio.bgm.stop();
    super.onRemove();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // Also while loading: the screen may turn sideways meanwhile.
    _fitCamera();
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
    if (_underCover(dog.position.x)) {
      _play('sfx_ui_tap', volume: 0.4);
      return;
    }
    if (p != null) {
      final dir = dog.facing;
      dog.launch(
        up: Course.bigJumpUpMin + Course.bigJumpUpExtra * p,
        forward:
            (Course.bigJumpForwardMin + Course.bigJumpForwardExtra * p) * dir,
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
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    leftHeld =
        keysPressed.contains(LogicalKeyboardKey.arrowLeft) ||
        keysPressed.contains(LogicalKeyboardKey.keyA);
    rightHeld =
        keysPressed.contains(LogicalKeyboardKey.arrowRight) ||
        keysPressed.contains(LogicalKeyboardKey.keyD);
    final space =
        keysPressed.contains(LogicalKeyboardKey.space) ||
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

  /// Whether the walk ended on a stretch that can be tried again on its own.
  bool get canRetryPart =>
      endless.value && (_failedOn?.startX ?? 0) > Course.finishX;

  /// Puts the dog back just before the stretch it missed, with that
  /// stretch reset, keeping the distance walked. The walk no longer counts
  /// toward the best.
  void retryPart() {
    final o = _failedOn;
    if (o == null) return;
    o.reset();
    dog.reset();
    dog.position.x = o.startX - 220;
    retried = true;
    oops = null;
    newBest = false;
    _failedOn = null;
    _statusTimer = 0;
    jumpCancel();
    status.value = WalkStatus.playing;
  }

  void restart() {
    retried = false;
    _failedOn = null;
    _clearEndless();
    dog.reset();
    _play('sfx_shake');
    status.value = WalkStatus.playing;
    progress.value = 0;
    distance.value = 0;
    oops = null;
    newBest = false;
    _lastMarker = 0;
    _statusTimer = 0;
    jumpCancel();
  }

  /// After the alarm walk: carry on past the lantern.
  void keepWalking() {
    endless.value = true;
    dog.state = DogState.idle;
    _statusTimer = 0;
    status.value = WalkStatus.playing;
  }

  /// Removes the stretches past the lantern; a new walk lays out new ones.
  void _clearEndless() {
    _obstacles.removeWhere((o) => o.startX > Course.finishX);
    world.removeAll(_endlessParts);
    _endlessParts.clear();
    _course = EndlessCourse(++_seed);
    _nextMarker = Course.meters.toInt() + Endless.markerEvery;
  }

  /// Adds stretches and marker posts ahead of the camera, and drops the
  /// ones far behind it.
  void _extendCourse() {
    final ahead = _camX + viewWidth * 2.5;
    while (_course.nextX < ahead) {
      for (final o in _course.next()) {
        o.build(_kit);
        _obstacles.add(o);
        _endlessParts.addAll(o.parts);
        world.addAll(o.parts);
      }
    }
    while (_markerX(_nextMarker) < ahead) {
      final post = MarkerPost(_nextMarker, _markerX(_nextMarker));
      _endlessParts.add(post);
      world.add(post);
      _nextMarker += Endless.markerEvery;
    }
    final behind = _camX - 1600;
    for (final o in _obstacles.where((o) => o.endX < behind).toList()) {
      if (o.startX <= Course.finishX) continue;
      _obstacles.remove(o);
      world.removeAll(o.parts);
      _endlessParts.removeWhere(o.parts.contains);
    }
  }

  /// Where the post for metre [m] goes, nudged out of any stretch.
  double _markerX(int m) {
    var x = Course.startX + m * Course.ppm;
    for (final o in _obstacles) {
      if (x > o.startX - 80 && x < o.endX + 80) x = o.endX + 80;
    }
    return x;
  }

  @override
  void update(double dt) {
    dt = math.min(dt, 1 / 20);
    super.update(dt);
    if (!isLoaded || !dog.isLoaded) return;
    if (endless.value) _extendCourse();
    final playing = status.value == WalkStatus.playing;
    for (final o in _obstacles) {
      if (playing || o is! PuddleHop) o.update(dt, dog);
    }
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
          : 0,
    );
  }

  void _updatePlaying(double dt) {
    final d = dog;

    // Charging a big jump.
    if (_jumpHeld && d.grounded && !_underCover(d.position.x)) {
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
      final before = d.position.x;
      final landed = d.updateAir(dt, landAt: _landAt);
      _airWalls(before);
      if (landed) {
        _play('sfx_land', volume: 0.6);
        _dust();
        d.state = DogState.idle;
        if (_inWater()) return _fail(Oops.wet);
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
        _walk(dir * Course.walkSpeed * dt);
        if (d.grounded && d.state != DogState.walk) {
          d.state = DogState.walk;
          d.play('walk', restart: false);
        }
      } else {
        d.state = DogState.idle;
      }
      if (d.grounded && _inWater()) return _fail(Oops.wet);
    } else if (!_jumpHeld) {
      d.state = DogState.idle;
    }

    final moving = !d.grounded || d.state == DogState.walk;
    for (final o in _obstacles) {
      if (d.position.x < o.startX - 1200 || d.position.x > o.endX + 600) {
        continue;
      }
      final hit = o.check(d, moving: moving);
      if (hit != null) {
        o.caught(hit, d);
        return _fail(hit, on: o);
      }
    }

    d.position.x = math.max(d.position.x, Course.backLimitX);
    final raw = (d.position.x - Course.startX) / Course.ppm;
    final m = endless.value
        ? math.max(0.0, raw)
        : raw.clamp(0.0, Course.meters).toDouble();
    progress.value = m;
    if (m > distance.value) distance.value = m;
    final markerStep = m < Course.meters ? 1 : Endless.markerEvery;
    final marker = (m / markerStep).floor() * markerStep;
    if (marker > _lastMarker) {
      _lastMarker = marker;
      if (m < Course.meters || endless.value) {
        _play(
          marker == Course.meters ? 'sfx_happy_yips' : 'sfx_marker_chime',
          volume: 0.5,
        );
      }
    }
    if (!endless.value && d.position.x >= Course.finishX && d.grounded) {
      _win();
    }
  }

  // ---- Ground, water and things overhead -----------------------------------

  Iterable<Floor> get _floors sync* {
    for (final o in _obstacles) {
      yield* o.floors;
    }
  }

  /// The highest surface under [x] that the paws at [feetY] can stand on.
  double _supportAt(double x, double feetY) {
    var y = Course.groundY;
    for (final f in _floors) {
      if (f.holds(x) && f.top >= feetY - 30 && f.top < y) y = f.top;
    }
    return y;
  }

  /// Landing surface when falling from [prevY] to [y] at [x].
  double? _landAt(double x, double prevY, double y) {
    double? land;
    for (final f in _floors) {
      if (f.holds(x) && prevY <= f.top + 1 && y >= f.top) {
        if (land == null || f.top < land) land = f.top;
      }
    }
    return land ?? (y >= Course.groundY ? Course.groundY : null);
  }

  /// Walks [dx] along the ground: stops at the side of anything taller than
  /// a step, steps up small ledges and falls off edges.
  void _walk(double dx) {
    final d = dog, y = d.position.y;
    var nx = d.position.x + dx;
    const paw = Course.pawHalfWidth;
    for (final f in _floors) {
      if (f.top >= y - 30) continue;
      if (dx > 0 && d.position.x + paw <= f.left && nx + paw > f.left) {
        nx = f.left - paw;
      } else if (dx < 0 &&
          d.position.x - paw >= f.right &&
          nx - paw < f.right) {
        nx = f.right + paw;
      }
    }
    final blocked = _coverEdge(d.position.x, nx);
    if (blocked != null) nx = blocked;
    d.position.x = nx;
    final under = _supportAt(nx, y);
    if (under > y + 2) {
      d.fall(dx.sign * Course.walkSpeed * 0.7);
    } else {
      d.position.y = under;
    }
  }

  /// Keeps a jumping dog out of the sides of stumps and out from under
  /// ledges.
  void _airWalls(double before) {
    final d = dog;
    const paw = Course.pawHalfWidth;
    for (final f in _floors) {
      if (d.position.y <= f.top + 6) continue;
      if (before + paw <= f.left && d.position.x + paw > f.left) {
        d.position.x = f.left - paw;
        d.stopX();
      } else if (before - paw >= f.right && d.position.x - paw < f.right) {
        d.position.x = f.right + paw;
        d.stopX();
      }
    }
    if (d.position.y < Course.groundY - 4) {
      final edge = _coverEdge(before, d.position.x);
      if (edge != null) {
        d.position.x = edge;
        d.stopX();
      }
    }
  }

  /// Where a dog moving from [from] to [to] in the air must stop so it
  /// doesn't fly into something low overhead, or null if it may go on.
  double? _coverEdge(double from, double to) {
    if (dog.grounded) return null;
    for (final o in _obstacles) {
      final c = o.noJump;
      if (c == null) continue;
      if (from <= c.$1 && to > c.$1) return c.$1;
      if (from >= c.$2 && to < c.$2) return c.$2;
    }
    return null;
  }

  bool _underCover(double x) {
    for (final o in _obstacles) {
      final c = o.noJump;
      if (c != null && x > c.$1 - 40 && x < c.$2 + 40) return true;
    }
    return false;
  }

  /// Whether the paws are in water (only when standing at ground level).
  bool _inWater() {
    if (dog.position.y < Course.groundY - 1) return false;
    final x = dog.position.x;
    for (final o in _obstacles) {
      for (final (l, r) in o.water) {
        if (x + Course.pawHalfWidth > l && x - Course.pawHalfWidth < r) {
          return true;
        }
      }
    }
    return false;
  }

  // ---- Endings ---------------------------------------------------------------

  void _saveBest() {
    final d = distance.value;
    if (!retried && d > best.value) bestStore.save(d);
  }

  /// The stretch at the dog's feet, for a wet ending.
  Obstacle? _obstacleAt(double x) {
    for (final o in _obstacles) {
      if (x >= o.startX - 60 && x <= o.endX + 60) return o;
    }
    return null;
  }

  void _fail(Oops kind, {Obstacle? on}) {
    jumpCancel();
    oops = kind;
    _failedOn = on ?? _obstacleAt(dog.position.x);
    newBest =
        endless.value &&
        !retried &&
        distance.value > best.value &&
        best.value > 0;
    _saveBest();
    if (!retried && distance.value > best.value) best.value = distance.value;
    status.value = WalkStatus.failed;
    _statusTimer = 0;
    switch (kind) {
      case Oops.wet:
        dog.state = DogState.fail;
        dog.play('fail');
        final splash = _atlas.info['splash']!;
        _atlas
            .animation('splash')
            .then(
              (a) => world.add(
                OneShotEffect(
                  a,
                  Vector2(
                    dog.position.x + 20 * dog.facing,
                    Course.groundY + 14,
                  ),
                  Vector2(splash.frameW, splash.frameH) * 0.9,
                ),
              ),
            );
        _play('sfx_splash');
      case Oops.spooked:
        dog.showPose('dog_sad');
      case Oops.pinecone:
        _play('sfx_land', volume: 0.7);
        dog.showPose('dog_sniff');
      case Oops.frog:
        _play('sfx_land', volume: 0.7);
        dog.showPose('dog_flop');
    }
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
    _atlas
        .animation('dust')
        .then(
          (a) => world.add(
            OneShotEffect(
              a,
              Vector2(dog.position.x, Course.groundY + 10),
              Vector2(info.frameW, info.frameH) * 0.8,
            ),
          ),
        );
  }

  void _updateCamera(double dt) {
    final w = viewWidth;
    final right = endless.value
        ? double.infinity
        : math.max(0.0, Course.finishX + 520 - w);
    final target = (dog.position.x - w * 0.36).clamp(0.0, right);
    // Ease towards the target so jumps don't jerk the view.
    _camX += (target - _camX) * math.min(1, dt * 6);
    camera.viewfinder.position = Vector2(_camX, 0);
  }

  /// Seconds since the walk failed or was won, for timing the overlays.
  double get statusTime => _statusTimer;
}
