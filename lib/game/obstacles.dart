import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

import 'course.dart';
import 'stages.dart';
import 'dog.dart';
import 'scenery.dart';

part 'obstacles_more.dart';

/// How a walk can end early. Nobody is ever hurt: the dog gets wet paws,
/// feels bad about startling the groundhog, or sits down after a bump.
enum Oops {
  /// Stepped or landed in water.
  wet,

  /// The groundhog turned round and saw the dog moving.
  spooked,

  /// Bumped into a rolling pinecone.
  pinecone,

  /// The frog landed on the dog.
  frog,

  /// Got in the way of the duck family crossing.
  ducks,
}

/// A top the dog can stand on, such as a stump, a stepping stone, a raft
/// or a tipping plank. Moving floors set [dx] and [dy] each frame, so the
/// dog standing on one moves with it.
class Floor {
  Floor(this.left, this.right, this.top, {this.slope = 0, this.spring = 0});

  double left;
  double right;

  /// World y of the surface at [left] (smaller is higher).
  double top;

  /// Change in y per pixel to the right, for a tilted plank.
  double slope;

  /// Upward speed a landing dog is bounced back up with; 0 for none.
  final double spring;

  /// How far the floor moved in the last frame.
  double dx = 0, dy = 0;

  /// Set by the walk when the dog bounces off it, for the obstacle to
  /// play a squash.
  bool bounced = false;

  bool holds(double x) => x >= left - 6 && x <= right + 6;

  /// World y of the surface at [x].
  double topAt(double x) => top + slope * (x.clamp(left, right) - left);

  /// Puts the floor somewhere new, remembering how far it moved.
  void moveTo(double l, double t, {double? width, double? slope}) {
    final w = width ?? right - left;
    dx = l - left;
    final before = topAt(l + w / 2 - dx);
    left = l;
    right = l + w;
    top = t;
    if (slope != null) this.slope = slope;
    dy = topAt(l + w / 2) - before;
  }
}

/// Images every obstacle needs, loaded once per walk.
class ObstacleKit {
  ObstacleKit._(this.ripple);

  final SpriteAnimation ripple;

  static const _files = [
    'rock_ledge',
    'fallen_trunk',
    'groundhog_away',
    'groundhog_turn',
    'groundhog_look',
    'groundhog_dive',
    'burrow',
    'frog_sit',
    'frog_crouch',
    'frog_leap',
    'frog_land',
    'pinecone',
    'stone_a',
    'stone_b',
    'stump_short',
    'stump_medium',
    'stump_tall',
  ];

  static Future<ObstacleKit> load(SpriteAnimation ripple) async {
    await Future.wait([
      for (final f in _files)
        Flame.images.load(Scene.current.image('obstacles/$f.png')),
      for (final p in PuddleSize.values)
        Flame.images.load(Scene.current.image('props/${p.file}')),
      Flame.images.load('ui/icons/icon_paw.png'),
      if (Scene.current.squirts)
        Flame.images.load(Scene.current.image('obstacles/clam.png')),
      for (final f in Scene.current.extras)
        Flame.images.load(Scene.current.image('obstacles/$f.png')),
    ]);
    return ObstacleKit._(ripple);
  }

  Image image(String name) =>
      Flame.images.fromCache(Scene.current.image('obstacles/$name.png'));
}

/// One stretch of the path with its own rules. Obstacles are plain objects:
/// their art goes straight into the world as [parts], so each piece can sit
/// in front of or behind the dog.
abstract class Obstacle {
  Obstacle(this.startX);

  final double startX;

  /// Where the stretch ends, so the next one can start after it.
  double get endX;

  final parts = <Component>[];
  List<Floor> get floors => const [];

  /// Ground-level water, as (left, right) of the wet part.
  List<(double, double)> get water => const [];

  /// Where jumping is impossible (something low overhead).
  (double, double)? get noJump => null;

  /// Creates [parts]. Called once before the parts are added to the world.
  void build(ObstacleKit kit);

  void update(double dt, Dog dog) {}

  /// Whether the dog has just been caught out, given whether it is moving.
  Oops? check(Dog dog, {required bool moving}) => null;

  /// The walk ended here; play this obstacle's side of it.
  void caught(Oops oops, Dog dog) {}
}

/// Draws with a callback, so obstacles can paint their moving parts.
class Painter extends Component {
  Painter(this.paint, {required int priority}) : super(priority: priority);

  final void Function(Canvas canvas) paint;

  @override
  void render(Canvas canvas) => paint(canvas);
}

/// A still image with its bottom-centre at [at].
class Prop extends SpriteComponent {
  Prop(
    Image image,
    Vector2 at, {
    double? width,
    double? height,
    int priority = 8,
  }) : super(
         sprite: Sprite(image),
         position: at,
         size: Vector2(
           width ?? image.width.toDouble(),
           height ?? image.height.toDouble(),
         ),
         anchor: Anchor.bottomCenter,
         priority: priority,
       );
}

void _drawImage(
  Canvas canvas,
  Image img,
  double cx,
  double bottom, {
  double scale = 1,
  bool flip = false,
  double angle = 0,
  Paint? paint,
}) {
  final w = img.width * scale, h = img.height * scale;
  canvas.save();
  canvas.translate(cx, bottom - h / 2);
  if (angle != 0) canvas.rotate(angle);
  if (flip) canvas.scale(-1, 1);
  canvas.drawImageRect(
    img,
    Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
    Rect.fromCenter(center: Offset.zero, width: w, height: h),
    paint ?? _imagePaint,
  );
  canvas.restore();
}

final _imagePaint = Paint()..filterQuality = FilterQuality.medium;

/// The dog's body, for bumping into things: half its width, and its height.
const double dogHalfWidth = 52;
const double dogHeight = 150;

// ---------------------------------------------------------------------------

/// A puddle on flat ground, as in the first 10 m.
class PuddleHop extends Obstacle {
  PuddleHop(this.size, double centerX) : super(centerX - size.width / 2);

  final PuddleSize size;

  double get centerX => startX + size.width / 2;

  @override
  double get endX => startX + size.width;

  @override
  List<(double, double)> get water {
    final half = size.width * Course.wetShare / 2;
    return [(centerX - half, centerX + half)];
  }

  @override
  void build(ObstacleKit kit) => parts.add(Puddle(size, centerX, kit.ripple));
}

// ---------------------------------------------------------------------------

/// A low rock ledge (no jumping under it) with water dripping from it in a
/// steady rhythm. Trot through the dry gaps.
class DripLedge extends Obstacle {
  DripLedge(super.startX, {required this.columns, required this.period})
    : assert(columns >= 1);

  final int columns;

  /// Seconds for one drip cycle; the water runs for [onShare] of it.
  final double period;
  static const onShare = 0.42;

  /// Seconds the drop takes to fall, before it can wet the dog.
  static const fallTime = 0.16;

  // Sprite measurements (assets/images/obstacles/rock_ledge.png).
  static const width = 1845.0, height = 400.0, ceiling = 208.0;
  static const openLeft = 480.0, openRight = 1450.0;

  double _t = 0;

  @override
  double get endX => startX + width;

  @override
  (double, double)? get noJump => (startX + 90, endX - 90);

  double columnX(int i) =>
      startX + openLeft + (openRight - openLeft) * (i + 1) / (columns + 1);

  /// 0..1 through column [i]'s cycle. Each column runs a little after the
  /// one before it, so a gap travels along the ledge.
  double _phase(int i) => ((_t / period) + 1 - i * 0.33) % 1.0;

  double get _ceilingY => Course.groundY - height + ceiling;

  /// Clams in the sand squirting up, in scenes that have them.
  Image? _clam;

  @override
  void build(ObstacleKit kit) {
    if (Scene.current.squirts) {
      // rock_ledge is a low patch of wet sand in these scenes.
      _clam = kit.image('clam');
      parts
        ..add(
          Prop(
            kit.image('rock_ledge'),
            Vector2(startX + width / 2, Course.groundY + 14),
            priority: 6,
          ),
        )
        ..add(Painter(_paintSquirts, priority: 25));
      return;
    }
    parts
      ..add(Painter(_paintWater, priority: 25))
      ..add(
        Prop(
          kit.image('rock_ledge'),
          Vector2(startX + width / 2, Course.groundY + 6),
          priority: 40,
        ),
      );
  }

  /// Jets reach well above a jump, so the only way past is to wait.
  static const jetHeight = 460.0;

  void _paintSquirts(Canvas canvas) {
    final clam = _clam!;
    final bottom = Course.groundY - 22, top = Course.groundY - jetHeight;
    for (var i = 0; i < columns; i++) {
      final x = columnX(i), p = _phase(i), on = p * period;
      if (p <= onShare) {
        // Rising: the jet shoots up, then plays at the top.
        final reach = (on / fallTime).clamp(0.0, 1.0);
        final y0 = bottom - (bottom - top) * reach;
        canvas
          ..drawRRect(
            RRect.fromLTRBR(x - 11, y0, x + 11, bottom, const Radius.circular(11)),
            _water,
          )
          ..drawRRect(
            RRect.fromLTRBR(x - 3, y0 + 6, x + 3, bottom, const Radius.circular(3)),
            _bead,
          );
        if (reach >= 1) {
          for (var k = 0; k < 3; k++) {
            final a = on * 9 + k * 2.1;
            canvas.drawCircle(
              Offset(x + 16 * math.sin(a), y0 + 8 + 10 * math.cos(a)),
              8,
              _bead,
            );
          }
        }
      } else {
        // Settling: the jet sinks back, then bubbles at the clam warn
        // that the next squirt is coming.
        final off = (p - onShare) * period;
        if (off < fallTime) {
          final y0 = top + (bottom - top) * (off / fallTime);
          canvas.drawRRect(
            RRect.fromLTRBR(x - 9, y0, x + 9, bottom, const Radius.circular(9)),
            _water,
          );
        }
        final toNext = (1 - p) * period;
        final r = 3 + 6 * (1 - (toNext / 0.6).clamp(0.0, 1.0));
        canvas.drawCircle(Offset(x, bottom - 6 - r), r, _bead);
      }
      _drawImage(canvas, clam, x, Course.groundY + 6);
    }
  }

  @override
  void update(double dt, Dog dog) => _t += dt;

  @override
  Oops? check(Dog dog, {required bool moving}) {
    for (var i = 0; i < columns; i++) {
      final p = _phase(i);
      if (p < fallTime / period || p > onShare) continue;
      if ((dog.position.x - columnX(i)).abs() < 36) return Oops.wet;
    }
    return null;
  }

  static final _water = Paint()..color = const Color(0xCCB9D3DF);
  static final _bead = Paint()..color = const Color(0xE6D8E7EE);
  static final _ring = Paint()
    ..color = const Color(0x99D8E7EE)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  void _paintWater(Canvas canvas) {
    final top = _ceilingY - 8, bottom = Course.groundY - 4;
    for (var i = 0; i < columns; i++) {
      final x = columnX(i), p = _phase(i), on = p * period;
      if (p <= onShare) {
        // Running: a thin stream that reaches the ground after fallTime.
        final reach = (on / fallTime).clamp(0.0, 1.0);
        final y1 = top + (bottom - top) * reach;
        canvas.drawRRect(
          RRect.fromLTRBR(x - 6, top, x + 6, y1, const Radius.circular(6)),
          _water,
        );
        if (reach >= 1) {
          final w = 34 + 10 * math.sin(on * 18);
          canvas.drawOval(
            Rect.fromCenter(center: Offset(x, bottom), width: w, height: w / 4),
            _ring,
          );
        }
      } else {
        // Dry: the tail of the stream falls away, then a bead swells up
        // under the rock, warning that the next drip is coming.
        final off = (p - onShare) * period;
        if (off < fallTime) {
          final y0 = top + (bottom - top) * (off / fallTime);
          canvas.drawRRect(
            RRect.fromLTRBR(x - 5, y0, x + 5, bottom, const Radius.circular(5)),
            _water,
          );
        }
        final toNext = (1 - p) * period;
        final r = 4 + 7 * (1 - (toNext / 0.6).clamp(0.0, 1.0));
        canvas.drawCircle(Offset(x, top + r), r, _bead);
      }
    }
  }
}

// ---------------------------------------------------------------------------

enum _Hog { away, turning, looking, turningBack, diving, hidden }

/// A fallen trunk (no jumping under it) and a groundhog that turns round
/// now and then. Move while its back is turned; stand still when it looks.
class GroundhogWatch extends Obstacle {
  GroundhogWatch(
    super.startX, {
    required this.rng,
    required this.awayTime,
    required this.warnTime,
  });

  final math.Random rng;

  /// Typical seconds the groundhog looks away; each turn varies around it.
  final double awayTime;

  /// Seconds of the turning pose before it can see the dog.
  final double warnTime;

  static const trunkWidth = 2272.0, trunkHeight = 520.0;
  static const lookTime = 1.6, turnBackTime = 0.3, diveTime = 0.45;

  /// How far back it can see the dog: about as far as the screen shows
  /// ahead of the dog, so it is always on screen when it spots you.
  static const sight = 820.0;

  double get hogX => startX + trunkWidth + 90;
  double get burrowX => hogX + 150;

  _Hog _state = _Hog.away;
  double _t = 0;
  double _stateTime = 0;
  late double _awayFor = _nextAway();
  late final Image _away, _turn, _look, _dive;

  double _nextAway() => awayTime * (0.65 + 0.7 * rng.nextDouble());

  /// Whether the dog has got past, out of its sight.
  bool _past = false;

  @override
  double get endX => burrowX + 220;

  @override
  (double, double)? get noJump => (startX + 90, startX + trunkWidth - 60);

  /// Whether the groundhog can see the dog right now.
  bool get looking => _state == _Hog.looking;

  @override
  void build(ObstacleKit kit) {
    _away = kit.image('groundhog_away');
    _turn = kit.image('groundhog_turn');
    _look = kit.image('groundhog_look');
    _dive = kit.image('groundhog_dive');
    parts
      ..add(
        Prop(
          kit.image('burrow'),
          Vector2(burrowX, Course.groundY + 8),
          priority: 7,
        ),
      )
      ..add(Painter(_paintHog, priority: 9))
      ..add(
        Prop(
          kit.image('fallen_trunk'),
          Vector2(startX + trunkWidth / 2, Course.groundY + 8),
          priority: 40,
        ),
      );
  }

  void _set(_Hog s) {
    _state = s;
    _stateTime = 0;
  }

  @override
  void update(double dt, Dog dog) {
    _t += dt;
    _stateTime += dt;
    // Once the dog is past, it goes back to minding its own business.
    final past = _past = dog.position.x > hogX + 70;
    switch (_state) {
      case _Hog.away:
        if (_stateTime > _awayFor && !past) _set(_Hog.turning);
      case _Hog.turning:
        if (_stateTime > warnTime) _set(_Hog.looking);
      case _Hog.looking:
        if (_stateTime > lookTime || past) _set(_Hog.turningBack);
      case _Hog.turningBack:
        if (_stateTime > turnBackTime) {
          _awayFor = _nextAway();
          _set(_Hog.away);
        }
      case _Hog.diving:
        if (_stateTime > diveTime) _set(_Hog.hidden);
      case _Hog.hidden:
        break;
    }
  }

  @override
  Oops? check(Dog dog, {required bool moving}) {
    if (!looking || !moving) return null;
    final x = dog.position.x;
    return x > hogX - sight && x < hogX + 70 ? Oops.spooked : null;
  }

  @override
  void caught(Oops oops, Dog dog) {
    if (oops == Oops.spooked) _set(_Hog.diving);
  }

  static final _bubble = Paint()..color = const Color(0xF2F1E8D8);
  static final _ink = Paint()
    ..color = const Color(0xFF3B302B)
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;

  void _paintHog(Canvas canvas) {
    _paintZone(canvas);
    final y = Course.groundY + 4;
    final bob = math.sin(_t * 3) * 2;
    switch (_state) {
      case _Hog.away:
        _drawImage(canvas, _away, hogX, y + bob);
        _note(canvas);
      case _Hog.turning || _Hog.turningBack:
        _drawImage(canvas, _turn, hogX, y);
      case _Hog.looking:
        _drawImage(canvas, _look, hogX, y);
        _alert(canvas);
      case _Hog.diving:
        final k = (_stateTime / diveTime).clamp(0.0, 1.0);
        _drawImage(
          canvas,
          _dive,
          hogX + (burrowX - 60 - hogX) * k,
          y + 40 * k * k,
          paint: Paint()..color = Color.fromRGBO(0, 0, 0, 1 - k * k),
        );
        _alert(canvas);
      case _Hog.hidden:
        break;
    }
  }

  static final _zone = Paint();
  static final _eyeLine = Paint()
    ..color = const Color(0xFF3B302B)
    ..strokeWidth = 7
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// The stretch of path the groundhog can see, drawn on the ground with an
  /// eye at its near end: faint while it looks away, glowing orange when it
  /// is about to turn and while it looks. Gone once the dog is past.
  void _paintZone(Canvas canvas) {
    if (_past || _state == _Hog.diving || _state == _Hog.hidden) return;
    final (alpha, open) = switch (_state) {
      _Hog.away => (0.3, false),
      _Hog.turning ||
      _Hog.turningBack => (0.35 + 0.25 * (0.5 + 0.5 * math.sin(_t * 18)), true),
      _ => (0.55, true),
    };
    final warm = _state != _Hog.away;
    final c = warm ? const Color(0xFFD9824F) : const Color(0xFFF1E8D8);
    _zone.color = c.withValues(alpha: alpha);
    final left = hogX - sight, right = hogX + 70, y = Course.groundY + 18;
    canvas.drawRRect(
      RRect.fromLTRBR(left, y - 18, right, y + 18, const Radius.circular(18)),
      _zone,
    );
    // The eye marker where its sight begins, on a little stake.
    final e = Offset(left + 40, y - 120);
    canvas.drawRect(Rect.fromLTWH(e.dx - 5, e.dy, 10, y - e.dy), _bubble);
    canvas.drawCircle(e, 44, _bubble);
    if (open) {
      canvas.drawOval(
        Rect.fromCenter(center: e, width: 58, height: 32),
        _eyeLine,
      );
      canvas.drawCircle(e, 9, _ink);
    } else {
      canvas.drawArc(
        Rect.fromCenter(center: e, width: 54, height: 28),
        0.2,
        math.pi - 0.4,
        false,
        _eyeLine,
      );
    }
  }

  /// A little hummed note above its head while it looks away.
  void _note(Canvas canvas) {
    _bubbleAt(
      canvas,
      Offset(hogX + 80, Course.groundY - 225 + math.sin(_t * 2) * 6),
      (c) {
        c.drawLine(const Offset(4, 9), const Offset(4, -11), _ink);
        c.drawLine(const Offset(4, -11), const Offset(11, -6), _ink);
        c.drawCircle(const Offset(-1, 9), 6, _ink);
      },
    );
  }

  /// "!" while it is looking.
  void _alert(Canvas canvas) {
    _bubbleAt(canvas, Offset(hogX - 60, Course.groundY - 235), (c) {
      c.drawLine(const Offset(0, -11), const Offset(0, 4), _ink);
      c.drawCircle(const Offset(0, 12), 3.2, _ink);
    });
  }

  /// A round speech bubble at [at], with [draw] painting its symbol around
  /// the origin, drawn large enough to read on a phone.
  void _bubbleAt(Canvas canvas, Offset at, void Function(Canvas) draw) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(1.8);
    canvas.drawCircle(Offset.zero, 24, _bubble);
    draw(canvas);
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------

/// Pinecones roll towards the dog at an even beat. Hop over them.
class PineconeRoll extends Obstacle {
  PineconeRoll(
    super.startX, {
    required this.length,
    required this.speed,
    required this.interval,
  });

  final double length;
  final double speed;
  final double interval;

  static const radius = 40.0;

  final _cones = <double>[];
  double _clock = 0;
  bool _stopped = false;
  late final Image _image;

  double get _spawnX => startX + length;

  @override
  double get endX => startX + length;

  @override
  void build(ObstacleKit kit) {
    _image = kit.image('pinecone');
    _fill();
    parts.add(Painter(_paint, priority: 15));
  }

  @override
  void update(double dt, Dog dog) {
    if (_stopped) return;
    _clock += dt;
    if (_clock >= interval) {
      _clock -= interval;
      _cones.add(_spawnX + 120);
    }
    for (var i = 0; i < _cones.length; i++) {
      _cones[i] -= speed * dt;
    }
    _cones.removeWhere((x) => x < startX);
  }

  @override
  Oops? check(Dog dog, {required bool moving}) {
    final feet = dog.position.y;
    if (feet < Course.groundY - radius * 1.6) return null;
    for (final x in _cones) {
      if (_alpha(x) < 0.5) continue;
      if ((x - dog.position.x).abs() < radius + dogHalfWidth - 14) {
        return Oops.pinecone;
      }
    }
    return null;
  }

  /// Fills the stretch with cones already rolling.
  void _fill() {
    for (var x = _spawnX; x > startX; x -= speed * interval) {
      _cones.add(x);
    }
  }

  @override
  void caught(Oops oops, Dog dog) {
    _stopped = true;
    // The cone that bumped the dog stops just in front of its nose.
    var best = 0, d = double.infinity;
    for (var i = 0; i < _cones.length; i++) {
      final dd = (_cones[i] - dog.position.x).abs();
      if (dd < d) (best, d) = (i, dd);
    }
    if (_cones.isNotEmpty) {
      _cones[best] = dog.position.x + dog.facing * (dogHalfWidth + radius + 30);
    }
  }

  /// Cones fade in at the top of the stretch and out at the bottom, so a
  /// dog waiting before it is safe.
  double _alpha(double x) =>
      ((x - startX) / 140).clamp(0.0, 1.0) *
      ((_spawnX + 160 - x) / 80).clamp(0.0, 1.0);

  void _paint(Canvas canvas) {
    for (final x in _cones) {
      final a = _alpha(x);
      if (a <= 0) continue;
      _drawImage(
        canvas,
        _image,
        x,
        Course.groundY + 4,
        angle: -x / radius,
        paint: Paint()
          ..color = Color.fromRGBO(0, 0, 0, a)
          ..filterQuality = FilterQuality.medium,
      );
    }
  }
}

// ---------------------------------------------------------------------------

/// One frog hopping between [a] and [b] on a fixed beat.
class _Frog {
  _Frog(this.a, this.b, this.offset);

  final double a, b, offset;
  double x = 0, lift = 0;
  int dir = 1;
  String pose = 'frog_sit';
  bool sitting = true;
  bool resting = false;
}

/// Frogs hop back and forth across the path on a steady rhythm. Jump over
/// one while it sits.
class FrogHop extends Obstacle {
  FrogHop(super.startX, {required this.count, required this.sitTime});

  final int count;
  final double sitTime;

  static const span = 340.0, crouch = 0.18, leap = 0.55, land = 0.14;
  static const leapHeight = 170.0;

  final _frogs = <_Frog>[];
  double _t = 0;
  bool _stopped = false;
  late final Map<String, Image> _img;

  double get _cycle => sitTime + crouch + leap + land;

  @override
  double get endX => startX + 260 + (count - 1) * 720 + span + 220;

  @override
  void build(ObstacleKit kit) {
    _img = {
      for (final n in ['frog_sit', 'frog_crouch', 'frog_leap', 'frog_land'])
        n: kit.image(n),
    };
    for (var i = 0; i < count; i++) {
      final a = startX + 260 + i * 720;
      _frogs.add(_Frog(a, a + span, i * 0.45 * _cycle));
    }
    _place();
    parts.add(Painter(_paint, priority: 15));
  }

  @override
  void update(double dt, Dog dog) {
    if (_stopped) return;
    _t += dt;
    _place();
  }

  void _place() {
    for (final f in _frogs) {
      if (f.resting) continue;
      final t = _t + f.offset;
      final hop = (t / _cycle).floor();
      final s = t - hop * _cycle;
      // Even hops go a -> b, odd hops b -> a.
      final from = hop.isEven ? f.a : f.b, to = hop.isEven ? f.b : f.a;
      f.dir = to > from ? 1 : -1;
      f.lift = 0;
      f.sitting = true;
      if (s < sitTime) {
        f.x = from;
        f.pose = 'frog_sit';
      } else if (s < sitTime + crouch) {
        f.x = from;
        f.pose = 'frog_crouch';
      } else if (s < sitTime + crouch + leap) {
        final k = (s - sitTime - crouch) / leap;
        f.x = from + (to - from) * k;
        f.lift = leapHeight * 4 * k * (1 - k);
        f.pose = 'frog_leap';
        f.sitting = false;
      } else {
        f.x = to;
        f.pose = 'frog_land';
      }
    }
  }

  @override
  Oops? check(Dog dog, {required bool moving}) {
    final dx = dog.position.x, feet = dog.position.y;
    for (final f in _frogs) {
      final bottom = Course.groundY - f.lift, top = bottom - 70;
      final overlapX = (f.x - dx).abs() < 42 + dogHalfWidth - 12;
      final overlapY = feet > top + 8 && feet - dogHeight < bottom;
      if (overlapX && overlapY) return Oops.frog;
    }
    return null;
  }

  @override
  void caught(Oops oops, Dog dog) {
    _stopped = true;
    // The nearest frog ends up sitting on the dog's back.
    _Frog? near;
    for (final f in _frogs) {
      if (near == null ||
          (f.x - dog.position.x).abs() < (near.x - dog.position.x).abs()) {
        near = f;
      }
    }
    if (near != null) {
      near
        ..resting = true
        ..x = dog.position.x - dog.facing * 18
        ..lift = Course.groundY - dog.position.y + 78
        ..pose = 'frog_sit';
    }
  }

  void _paint(Canvas canvas) {
    for (final f in _frogs) {
      // The frog art faces left.
      _drawImage(
        canvas,
        _img[f.pose]!,
        f.x,
        Course.groundY + 2 - f.lift,
        flip: f.dir > 0,
      );
    }
  }
}

// ---------------------------------------------------------------------------

/// A stream with stepping stones. Charge a big jump and land on each stone.
class SteppingStones extends Obstacle {
  SteppingStones(super.startX, {required this.gaps, required this.stoneTop});

  /// Open water before each stone and after the last, edge to edge.
  final List<double> gaps;

  /// Width of the part of each stone the dog can stand on.
  final double stoneTop;

  static const stoneDrawWidth = 190.0;
  static const surfaceRise = 28.0;

  late final List<Floor> _floors = _layout();
  late final double _end;

  List<Floor> _layout() {
    final floors = <Floor>[];
    var x = startX + 60; // Bank edge.
    for (var i = 0; i < gaps.length - 1; i++) {
      final left = x + gaps[i];
      floors.add(Floor(left, left + stoneTop, Course.groundY - surfaceRise));
      x = left + stoneTop;
    }
    _end = x + gaps.last + 60;
    return floors;
  }

  /// The near bank's edge, and where the far bank starts.
  double get nearBank => startX + 60;
  double get farBank => _end - 60;

  @override
  double get endX {
    _floors;
    return _end + 60;
  }

  @override
  List<Floor> get floors => _floors;

  @override
  List<(double, double)> get water {
    _floors;
    return [(startX + 90, _end - 90)];
  }

  @override
  void build(ObstacleKit kit) {
    final floors = _floors;
    _addWater(parts, kit, startX + 40, _end - 40);
    for (final (i, f) in floors.indexed) {
      final img = kit.image(i.isEven ? 'stone_a' : 'stone_b');
      final w = math.max(stoneDrawWidth, stoneTop + 50);
      final h = img.height * w / img.width;
      parts.add(
        Prop(
          img,
          Vector2((f.left + f.right) / 2, f.top + h - 6),
          width: w,
          height: h,
          priority: 12,
        ),
      );
    }
  }
}

/// Water from [from] to [to], drawn as stretched large puddles.
void _addWater(List<Component> parts, ObstacleKit kit, double from, double to) {
  const p = PuddleSize.large;
  final n = math.max(1, ((to - from) / 900).ceil());
  final w = (to - from) / n;
  for (var i = 0; i < n; i++) {
    parts.add(
      Prop(
        Flame.images.fromCache(Scene.current.image('props/${p.file}')),
        Vector2(from + w * (i + 0.5), Course.groundY + 8 + p.height / 2),
        width: w + 60,
        height: p.height * 1.25,
        priority: 10,
      ),
    );
  }
}

// ---------------------------------------------------------------------------

enum StumpSize {
  short('stump_short', 116, 177),
  medium('stump_medium', 155, 153),
  tall('stump_tall', 215, 158);

  const StumpSize(this.image, this.height, this.width);

  final String image;
  final double height;
  final double width;

  /// Where the paws rest, measured down from the top of the image.
  double get surfaceDrop => 14;

  /// Share of the width the dog can stand on.
  double get standWidth => width * 0.62;
}

/// Stumps of different heights with water between them. Land on the paw
/// marks.
class StumpHop extends Obstacle {
  StumpHop(super.startX, {required this.stumps, required this.gaps});

  final List<StumpSize> stumps;

  /// Water between stump tops, edge to edge (one fewer than [stumps]).
  final List<double> gaps;

  late final List<double> _centers;
  late final List<Floor> _floors = _layout();
  late final Image _paw;

  List<Floor> _layout() {
    final floors = <Floor>[], centers = <double>[];
    var x = startX + 120;
    for (var i = 0; i < stumps.length; i++) {
      final s = stumps[i];
      if (i > 0) x += gaps[i - 1];
      centers.add(x + s.standWidth / 2);
      floors.add(
        Floor(
          x,
          x + s.standWidth,
          Course.groundY - s.height + s.surfaceDrop + 4,
        ),
      );
      x += s.standWidth;
    }
    _centers = centers;
    return floors;
  }

  @override
  double get endX => floors.last.right + stumps.last.width / 2 + 180;

  @override
  List<Floor> get floors => _floors;

  @override
  List<(double, double)> get water {
    _floors;
    return [(_centers.first + 30, _centers.last - 30)];
  }

  @override
  void build(ObstacleKit kit) {
    _paw = Flame.images.fromCache('ui/icons/icon_paw.png');
    _floors;
    final centers = _centers;
    _addWater(parts, kit, centers.first, centers.last);
    for (var i = 0; i < stumps.length; i++) {
      parts.add(
        Prop(
          kit.image(stumps[i].image),
          Vector2(centers[i], Course.groundY + 4),
          priority: 12,
        ),
      );
    }
    parts.add(Painter(_paintPaws, priority: 13));
  }

  static final _pawPaint = Paint()
    ..colorFilter = const ColorFilter.mode(Color(0xB0573C2C), BlendMode.srcIn);

  void _paintPaws(Canvas canvas) {
    for (final f in _floors.skip(1)) {
      final c = Offset((f.left + f.right) / 2, f.top - 2);
      canvas.drawImageRect(
        _paw,
        Rect.fromLTWH(0, 0, _paw.width.toDouble(), _paw.height.toDouble()),
        Rect.fromCenter(center: c, width: 40, height: 17),
        _pawPaint,
      );
    }
  }
}
