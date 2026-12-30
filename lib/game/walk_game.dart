import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'package:flame/events.dart';

import '../audio_ext.dart';
import '../services/stage_records.dart';
import 'anim_atlas.dart';
import 'course.dart';
import 'dog.dart';
import 'obstacles.dart';
import 'scenery.dart';
import 'stages.dart';
import 'walk_music.dart';
import 'wardrobe.dart';

enum WalkStatus { playing, failed, won }

/// One stage of the walk, from the start to its finish lantern, timed.
/// The best time for the stage is saved when it is finished.
///
/// Controls come from the Flutter buttons drawn over it ([leftHeld],
/// [rightHeld], [jumpDown]/[jumpPull]/[jumpUp]) or the keyboard.
class WalkGame extends FlameGame with KeyboardEvents implements CameraInfo {
  WalkGame({
    this.music = false,
    this.sound = true,
    required this.stage,
    this.records = const StageRecords(),
    this.alarm = false,
  });

  /// Play background music (practice walks; a real alarm is loud enough).
  final bool music;
  final bool sound;
  final Stage stage;
  final StageRecords records;

  /// A walk to turn off a ringing alarm: it pays its stars (up to the
  /// daily cap) even without a new best.
  final bool alarm;

  /// Metres walked: where the dog is now, never less than 0.
  final progress = ValueNotifier<double>(0);

  /// Seconds since the dog first moved this attempt.
  final elapsed = ValueNotifier<double>(0);
  bool _clockRunning = false;

  /// The best time for this stage before this attempt, if any.
  final best = ValueNotifier<double?>(null);

  final status = ValueNotifier<WalkStatus>(WalkStatus.playing);

  /// What ended the walk, when [status] is failed.
  Oops? oops;

  /// Whether the finished walk beat the saved best time.
  bool newBest = false;

  /// Stars earned by the finished walk, 1 to 3.
  int stars = 0;

  /// Stars this walk paid into the shop.
  int earned = 0;

  /// Super jump charge, 0..1, or null when the super jump button isn't
  /// charging.
  final charge = ValueNotifier<double?>(null);

  bool leftHeld = false;
  bool rightHeld = false;

  late final AnimAtlas _atlas;
  late final Dog dog;
  late final ObstacleKit _kit;
  final _obstacles = <Obstacle>[];
  double _camX = 0;

  // Super jump button state.
  bool _superHeld = false;
  double _superHeldFor = 0;
  bool _keyboardJump = false;
  bool _keyboardSuper = false;

  double _statusTimer = 0;
  int _lastMarker = 0;
  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    // Paw steps would keep looping in the background (background audio is
    // on for ringing alarms).
    if (state == AppLifecycleState.resumed) {
      _steps?.resume();
    } else {
      _steps?.pause();
    }
  }

  AudioPlayer? _steps;
  bool _removed = false;

  @override
  double get cameraX => _camX;

  @override
  double get viewWidth => size.x / camera.viewfinder.zoom;

  @override
  Future<void> onLoad() async {
    Scene.current = stage.scene;
    _atlas = await AnimAtlas.load();
    camera.viewfinder.anchor = Anchor.topLeft;
    _fitCamera();

    world.add(Backdrop(this));
    world.add(Twinkles(this, _atlas));
    _kit = await ObstacleKit.load(await _atlas.animation('ripple'));
    for (final o in stage.build()) {
      o.build(_kit);
      _obstacles.add(o);
      world.addAll(o.parts);
    }
    best.value = await records.best(stage);
    for (var m = _markerStep; m < stage.metres; m += _markerStep) {
      world.add(MarkerPost(m, _markerX(m)));
    }
    world.add(FinishLantern(stage.finishX + 60));
    dog = Dog(_atlas);
    await world.add(dog);
    world.add(Foreground(this));

    if (sound) {
      await FlameAudio.audioCache.loadAll([
        for (final s in _sfx) 'sfx/$s.$audioExt',
      ]);
      _steps = await FlameAudio.loop('sfx/sfx_paw_steps.$audioExt', volume: 0);
      // Closed while still loading: stay quiet.
      if (music && !_removed) {
        WalkMusic.shared.start(
          this,
          'music/${stage.scene.music}.$audioExt',
        );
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

  /// A post every metre on the 10 m walk, every 5 m on longer ones.
  int get _markerStep => stage.metres <= Course.meters ? 1 : 5;

  @override
  void onRemove() {
    _steps?.dispose();
    _removed = true;
    if (music) WalkMusic.shared.stop(this);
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

  /// A small jump, straight away. It goes the way the dog is walking.
  void jump() {
    if (status.value != WalkStatus.playing) return;
    _clockRunning = true;
    if (_superHeld || !dog.grounded) return;
    if (dog.state == DogState.fail || dog.state == DogState.win) return;
    if (_underCover(dog.position.x)) {
      _play('sfx_ui_tap', volume: 0.4);
      return;
    }
    final dir = rightHeld ? 1 : (leftHeld ? -1 : 0);
    if (dir != 0) dog.facing = dir;
    dog.launch(
      up: Course.smallJumpUp,
      forward: Course.smallJumpForward * dir,
      big: false,
    );
    _play('sfx_jump_small');
  }

  /// The super jump button went down: start charging.
  void superDown() {
    if (status.value != WalkStatus.playing) return;
    _superHeld = true;
    _superHeldFor = 0;
  }

  /// The super jump button was let go: leap with the charge built so far.
  void superUp() {
    if (!_superHeld) return;
    _superHeld = false;
    final p = charge.value;
    charge.value = null;
    dog.aimPower = null;
    if (p == null) return;
    if (status.value != WalkStatus.playing || !dog.grounded) return;
    if (dog.state == DogState.fail || dog.state == DogState.win) return;
    if (_underCover(dog.position.x)) {
      _play('sfx_ui_tap', volume: 0.4);
      return;
    }
    final dir = dog.facing;
    dog.launch(
      up: Course.bigJumpUpMin + Course.bigJumpUpExtra * p,
      forward:
          (Course.bigJumpForwardMin + Course.bigJumpForwardExtra * p) * dir,
      big: true,
    );
    _play('sfx_jump_big');
  }

  void superCancel() {
    _superHeld = false;
    charge.value = null;
    dog.aimPower = null;
  }

  /// Forgets held buttons and keys. The on-screen buttons are hidden while
  /// the end panel shows, so their release can be missed.
  void _releaseInput() {
    leftHeld = false;
    rightHeld = false;
    _keyboardJump = false;
    _keyboardSuper = false;
    superCancel();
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
    if (space && !_keyboardJump) jump();
    _keyboardJump = space;
    final sup =
        keysPressed.contains(LogicalKeyboardKey.shiftLeft) ||
        keysPressed.contains(LogicalKeyboardKey.shiftRight) ||
        keysPressed.contains(LogicalKeyboardKey.keyS) ||
        keysPressed.contains(LogicalKeyboardKey.arrowDown);
    if (sup && !_superHeld) {
      _keyboardSuper = true;
      superDown();
    } else if (!sup && _superHeld && _keyboardSuper) {
      _keyboardSuper = false;
      superUp();
    }
    return KeyEventResult.handled;
  }

  // ---- Rules ---------------------------------------------------------------

  void restart() {
    _releaseInput();
    dog.reset();
    _camX = 0;
    camera.viewfinder.position = Vector2(_camX, 0);
    _resetObstacles();
    _play('sfx_shake');
    status.value = WalkStatus.playing;
    progress.value = 0;
    elapsed.value = 0;
    _clockRunning = false;
    oops = null;
    newBest = false;
    stars = 0;
    _lastMarker = 0;
    _statusTimer = 0;
    superCancel();
  }

  /// Puts every obstacle back as it was at the start, so each attempt
  /// at the stage is the same.
  void _resetObstacles() {
    for (final o in _obstacles) {
      world.removeAll(o.parts);
    }
    _obstacles.clear();
    for (final o in stage.build()) {
      o.build(_kit);
      _obstacles.add(o);
      world.addAll(o.parts);
    }
  }

  /// Where the post for metre [m] goes, nudged out of any stretch.
  double _markerX(int m) {
    var x = Course.startX + m * Course.ppm;
    // The 10 m walk keeps a post at every metre, as it always has.
    if (_markerStep == 1) return x;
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
    final playing = status.value == WalkStatus.playing;
    // A dog standing on a raft or a tipping plank moves with it.
    final riding = playing && dog.grounded ? _floorUnder() : null;
    for (final o in _obstacles) {
      if (playing || o is! PuddleHop) o.update(dt, dog);
    }
    if (riding != null && status.value == WalkStatus.playing) {
      dog.position.x += riding.dx;
      dog.position.y = riding.topAt(dog.position.x);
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
    if (_clockRunning) {
      elapsed.value += dt;
    } else if (leftHeld || rightHeld || _superHeld) {
      _clockRunning = true;
    }

    // Charging a super jump. It only builds while the dog stands on
    // something, so holding the button mid-air charges from the landing.
    if (_superHeld && d.grounded && !_underCover(d.position.x)) {
      final before = charge.value;
      _superHeldFor += dt;
      final p = Course.superPower(_superHeldFor);
      // A fresh climb (first press, or after the pause at full power).
      if (before == null || p < before) _play('sfx_charge', volume: 0.5);
      charge.value = p;
      d.aimPower = p;
      if (d.state != DogState.charge) {
        d.state = DogState.charge;
        d.play('charge');
      }
    }

    if (!d.grounded) {
      final before = d.position.x;
      // Walls first, so a dog stopped by the side of something lands on
      // whatever it was stopped above.
      final landed = d.updateAir(
        dt,
        landAt: (_, prevY, y) {
          _airWalls(before);
          return _landAt(d.position.x, prevY, y);
        },
      );
      _airWalls(before);
      if (landed) {
        final under = _floorUnder();
        if (under != null && under.spring > 0) {
          // A bouncy top sends the dog straight back up, high.
          under.bounced = true;
          _play('sfx_jump_big', volume: 0.7);
          // It springs from the middle of the cap, so every bounce is the
          // same.
          d.position.x = (under.left + under.right) / 2;
          d.launch(up: under.spring, forward: d.facing * 360, big: true);
          return;
        }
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
    } else if (!_superHeld) {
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
        return _fail(hit);
      }
    }

    d.position.x = math.max(d.position.x, Course.backLimitX);
    final raw = (d.position.x - Course.startX) / Course.ppm;
    final m = raw.clamp(0.0, stage.metres).toDouble();
    progress.value = m;
    final marker = (m / _markerStep).floor() * _markerStep;
    if (marker > _lastMarker) {
      _lastMarker = marker;
      if (m < stage.metres) _play('sfx_marker_chime', volume: 0.5);
    }
    if (d.position.x >= stage.finishX && d.grounded) _win();
  }

  // ---- Ground, water and things overhead -----------------------------------

  Iterable<Floor> get _floors sync* {
    for (final o in _obstacles) {
      yield* o.floors;
    }
  }

  /// The floor the paws are standing on, if any.
  Floor? _floorUnder() {
    final x = dog.position.x, y = dog.position.y;
    for (final f in _floors) {
      if (f.holds(x) && (f.topAt(x) - y).abs() < 3) return f;
    }
    return null;
  }

  /// The highest surface under [x] that the paws at [feetY] can stand on.
  double _supportAt(double x, double feetY) {
    var y = Course.groundY;
    for (final f in _floors) {
      final t = f.topAt(x);
      if (f.holds(x) && t >= feetY - 30 && t < y) y = t;
    }
    return y;
  }

  /// Landing surface when falling from [prevY] to [y] at [x].
  double? _landAt(double x, double prevY, double y) {
    double? land;
    for (final f in _floors) {
      final t = f.topAt(x);
      // A floor rising into the paws still catches them.
      if (f.holds(x) && prevY <= t + 1 + math.max(0, -f.dy) && y >= t) {
        if (land == null || t < land) land = t;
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
      if (dx > 0 &&
          f.topAt(f.left) < y - 30 &&
          d.position.x + paw <= f.left &&
          nx + paw > f.left) {
        nx = f.left - paw;
      } else if (dx < 0 &&
          f.topAt(f.right) < y - 30 &&
          d.position.x - paw >= f.right &&
          nx - paw < f.right) {
        nx = f.right + paw;
      }
    }
    final blocked = _coverEdge(d.position.x, nx);
    if (blocked != null) nx = blocked;
    d.position.x = nx;
    final under = _supportAt(nx, y);
    // Walking down a tilted plank follows it rather than falling.
    final slopeDown = under < Course.groundY && under <= y + 26;
    if (under > y + 2 && !slopeDown) {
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
      if (before + paw <= f.left &&
          d.position.y > f.topAt(f.left) + 6 &&
          d.position.x + paw > f.left) {
        d.position.x = f.left - paw;
        d.stopX();
      } else if (before - paw >= f.right &&
          d.position.y > f.topAt(f.right) + 6 &&
          d.position.x - paw < f.right) {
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

  void _fail(Oops kind) {
    _releaseInput();
    oops = kind;
    _clockRunning = false;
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
      case Oops.spooked || Oops.ducks:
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
    _releaseInput();
    _clockRunning = false;
    final t = elapsed.value;
    stars = stage.starsFor(t);
    newBest = best.value == null || t < best.value!;
    final before = best.value == null ? 0 : stage.starsFor(best.value!);
    records.save(stage, t);
    earned = alarm
        ? Wardrobe.payAlarm(stars)
        : Wardrobe.stageReward(stars, before);
    if (!alarm) Wardrobe.earn(earned);
    status.value = WalkStatus.won;
    progress.value = stage.metres;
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
    final right = math.max(0.0, stage.finishX + 520 - w);
    final target = (dog.position.x - w * 0.36).clamp(0.0, right);
    // Ease towards the target so jumps don't jerk the view.
    _camX += (target - _camX) * math.min(1, dt * 6);
    camera.viewfinder.position = Vector2(_camX, 0);
  }

  /// Seconds since the walk failed or was won, for timing the overlays.
  double get statusTime => _statusTimer;
}
