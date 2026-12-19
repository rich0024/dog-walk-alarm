part of 'obstacles.dart';

// Obstacles added after the first six: bouncy mushrooms, a sweeping
// sprinkler, a duck family crossing, a hay bale seesaw, and things that
// float (a raft, or a chain of moving tops).

/// A bouncy mushroom in front of a rock too tall to jump. Hop on the cap
/// and it springs the dog up onto the rock; then hop clear of the pond on
/// the far side.
class BounceMushroom extends Obstacle {
  BounceMushroom(super.startX, {required this.pond});

  /// Width of the pond after the rock.
  final double pond;

  static const capRise = 135.0, capHalf = 88.0;

  /// The rock is just higher than the biggest jump from the ground.
  static const rockRise = 470.0, rockWidth = 640.0;
  static const bounceUp = 1750.0;

  double get mushX => startX + 200;
  double get rockLeft => mushX + 116;
  double get rockRight => rockLeft + rockWidth;

  late final Floor _cap = Floor(
    mushX - capHalf,
    mushX + capHalf,
    Course.groundY - capRise,
    spring: bounceUp,
  );
  late final Floor _rock = Floor(
    rockLeft,
    rockRight,
    Course.groundY - rockRise,
  );
  late final List<Floor> _floors = [_cap, _rock];

  double _squash = 0;
  late final Image _mushroom;

  @override
  double get endX => rockRight + pond + 250;

  @override
  List<Floor> get floors => _floors;

  @override
  List<(double, double)> get water => [(rockRight - 10, rockRight + pond)];

  @override
  void build(ObstacleKit kit) {
    _mushroom = kit.image('mushroom');
    final rock = kit.image('tall_rock');
    const w = rockWidth + 60, h = rockRise + 40;
    _addWater(parts, kit, rockRight - 40, rockRight + pond + 30);
    parts
      ..add(
        Prop(
          rock,
          Vector2(
            (rockLeft + rockRight) / 2,
            Course.groundY - rockRise + h - 18,
          ),
          width: w,
          height: h,
          priority: 12,
        ),
      )
      ..add(Painter(_paint, priority: 12));
  }

  @override
  void update(double dt, Dog dog) {
    if (_cap.bounced) {
      _cap.bounced = false;
      _squash = 0.28;
    }
    _squash = math.max(0, _squash - dt);
  }

  void _paint(Canvas canvas) {
    // Squashes down and wobbles back after a bounce.
    final k = _squash / 0.28;
    final sy = 1 - 0.22 * math.sin(k * math.pi) * k;
    const h = 150.0;
    final w = _mushroom.width * h / _mushroom.height;
    canvas.save();
    canvas.translate(mushX, Course.groundY + 8);
    canvas.scale(2 - sy, sy);
    canvas.drawImageRect(
      _mushroom,
      Rect.fromLTWH(0, 0, _mushroom.width * 1.0, _mushroom.height * 1.0),
      Rect.fromLTWH(-w / 2, -h, w, h),
      _imagePaint,
    );
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------

/// A lawn sprinkler whose jet sweeps back and forth across the path. Hop
/// over the jet as it comes by.
class Sprinkler extends Obstacle {
  Sprinkler(super.startX, {required this.period});

  /// Seconds for one sweep there and back.
  final double period;

  /// How far along the path the jet lands at the ends of its sweep.
  static const reach = 500.0;

  /// Height of the nozzle, and of the jet's top as a share of its length.
  static const nozzle = 34.0, arch = 0.29;

  double get headX => startX + reach + 160;

  double _t = 0;
  late final Image _head;

  @override
  double get endX => headX + reach + 200;

  /// Where the jet lands now, relative to the head.
  double get _land => reach * math.sin(_t / period * 2 * math.pi);

  /// Height of the jet above the ground at [x], or null where there is none.
  double? jetAt(double x) {
    final l = _land;
    if (l.abs() < 1) return null;
    final u = (x - headX) / l;
    if (u < -1e-6 || u > 1 + 1e-6) return null;
    return nozzle * (1 - u) + 4 * arch * l.abs() * u * (1 - u);
  }

  @override
  void build(ObstacleKit kit) {
    _head = kit.image('sprinkler');
    parts
      ..add(Painter(_paintJet, priority: 24))
      ..add(Prop(_head, Vector2(headX, Course.groundY + 10), priority: 25));
  }

  @override
  void update(double dt, Dog dog) => _t += dt;

  @override
  Oops? check(Dog dog, {required bool moving}) {
    final feet = Course.groundY - dog.position.y;
    for (final dx in const [-34.0, 0.0, 34.0]) {
      final h = jetAt(dog.position.x + dx);
      if (h == null) continue;
      if (feet < h + 6 && feet + dogHeight * 0.8 > h - 6) return Oops.wet;
    }
    return null;
  }

  static final _jet = Paint()
    ..color = const Color(0xCCB9D3DF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 12
    ..strokeCap = StrokeCap.round;
  static final _core = Paint()
    ..color = const Color(0xE6E4EEF2)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  static final _drop = Paint()..color = const Color(0xD9D8E7EE);

  void _paintJet(Canvas canvas) {
    final l = _land;
    if (l.abs() < 8) return;
    final path = Path()..moveTo(headX, Course.groundY - nozzle);
    const n = 24;
    for (var i = 1; i <= n; i++) {
      final x = headX + l * i / n;
      path.lineTo(x, Course.groundY - (jetAt(x) ?? 0));
    }
    canvas
      ..drawPath(path, _jet)
      ..drawPath(path, _core);
    // Drops break off along the jet, and splash where it lands.
    for (var k = 0; k < 7; k++) {
      final u = ((_t * 1.7 + k / 7) % 1.0);
      final x = headX + l * u;
      final h = jetAt(x) ?? 0;
      canvas.drawCircle(
        Offset(x + 6 * math.sin(k * 2.3), Course.groundY - h + 10 + 8 * u),
        4,
        _drop,
      );
    }
    final lx = headX + l;
    for (var k = 0; k < 4; k++) {
      final a = _t * 11 + k * 1.6;
      canvas.drawCircle(
        Offset(
          lx + 18 * math.cos(a),
          Course.groundY - 6 - 10 * (math.sin(a)).abs(),
        ),
        5,
        _drop,
      );
    }
  }
}

// ---------------------------------------------------------------------------

/// One duck in a crossing, setting off [start] seconds into the cycle.
class _Duck {
  const _Duck(this.start, {this.mother = false});

  final double start;
  final bool mother;
}

/// A duck family crosses the path from the front garden to the pond at
/// the back, then a straggler follows. Wait for them; don't startle them.
class DuckCrossing extends Obstacle {
  DuckCrossing(super.startX, {required this.cycle, required this.stragglers});

  /// Seconds between one family crossing and the next.
  final double cycle;

  /// Ducklings that cross on their own after the family.
  final int stragglers;

  /// Seconds a duck takes from the front of the garden to the back.
  static const crossTime = 2.6;

  /// A duck is on the path for this part of its walk.
  static const onPathFrom = 0.52, onPathTo = 0.84;

  double get crossX => startX + 650;

  late final List<_Duck> _ducks = [
    const _Duck(0, mother: true),
    for (var i = 1; i <= 4; i++) _Duck(0.36 * i + 0.1),
    for (var i = 0; i < stragglers; i++) _Duck(3.7 + 1.25 * i),
  ];

  double _t = 0;
  bool _startled = false;
  double _startledAt = 0;
  late final Image _mom1, _mom2, _baby1, _baby2;

  @override
  double get endX => crossX + 520;

  @override
  void build(ObstacleKit kit) {
    _mom1 = kit.image('duck_a');
    _mom2 = kit.image('duck_b');
    _baby1 = kit.image('duckling_a');
    _baby2 = kit.image('duckling_b');
    parts
      ..add(Painter((c) => _paint(c, front: false), priority: 9))
      // In front of the foreground grass, so they are easy to see coming.
      ..add(Painter((c) => _paint(c, front: true), priority: 55));
  }

  /// How far along its walk duck [d] is: below 0 waiting in the flowers,
  /// above 1 gone into the pond.
  double _k(_Duck d) {
    final t = _startled ? _startledAt : _t;
    return ((t - d.start) % cycle) / crossTime;
  }

  ({double x, double y, double scale}) _where(double k) => (
    x: crossX + 130 - 260 * k,
    y: Course.groundY + 160 - 230 * k,
    scale: 1.8 - 0.5 * k,
  );

  @override
  void update(double dt, Dog dog) {
    if (_startled) {
      _t += dt;
      return;
    }
    _t += dt;
  }

  @override
  Oops? check(Dog dog, {required bool moving}) {
    for (final d in _ducks) {
      final k = _k(d);
      if (k < onPathFrom || k > onPathTo) continue;
      final at = _where(k);
      if ((dog.position.x - at.x).abs() < dogHalfWidth + 60) {
        return Oops.ducks;
      }
    }
    return null;
  }

  @override
  void caught(Oops oops, Dog dog) {
    _startled = true;
    _startledAt = _t;
  }

  void _paint(Canvas canvas, {required bool front}) {
    for (final d in _ducks) {
      final k = _k(d);
      if (k > 1.05) continue;
      final at = _where(k.clamp(-0.1, 1.05));
      if ((at.y > Course.groundY) != front) continue;
      // Fade in from the flowers at the front, out into the pond at the back.
      final a =
          ((k + 0.12) / 0.12).clamp(0.0, 1.0) *
          ((1.05 - k) / 0.12).clamp(0.0, 1.0);
      if (a <= 0) continue;
      final step = (_t * 5 + d.start * 3).floor().isEven;
      final img = d.mother ? (step ? _mom1 : _mom2) : (step ? _baby1 : _baby2);
      // A startled duck flaps a little hop on the spot.
      final hop = _startled
          ? 18 * (math.sin(_t * 14 + d.start * 5)).abs()
          : 0.0;
      _drawImage(
        canvas,
        img,
        at.x,
        at.y - hop,
        scale: at.scale,
        paint: Paint()
          ..color = Color.fromRGBO(0, 0, 0, a)
          ..filterQuality = FilterQuality.medium,
      );
    }
  }
}

// ---------------------------------------------------------------------------

/// A plank on a hay bale over mud, tipping towards whichever side the dog
/// stands on. Walk up it and hop onto the wall before it tips into the mud.
class HaySeesaw extends Obstacle {
  HaySeesaw(super.startX, {required this.creak});

  /// Seconds the plank waits, creaking, before it tips.
  final double creak;

  static const halfLength = 380.0, baleRise = 150.0, thickness = 16.0;
  static const wallRise = 360.0, wallWidth = 460.0, wallGap = 200.0;
  static const tipTime = 0.45;

  /// The most the plank tilts: one end resting on the ground.
  static final maxTilt = math.asin((baleRise - thickness) / halfLength);

  double get bankX => startX + 220;
  double get pivotX => bankX - 10 + halfLength * math.cos(maxTilt);
  double get pivotY => Course.groundY - baleRise;
  double get wallLeft => pivotX + halfLength * math.cos(maxTilt) + wallGap;

  /// Tilt in radians: negative is the left end down.
  double _tilt = -maxTilt;
  int _side = -1;
  double _waited = 0;

  late final Floor _plank = Floor(0, 1, 0);
  late final Floor _wall = Floor(
    wallLeft,
    wallLeft + wallWidth,
    Course.groundY - wallRise,
  );
  late final List<Floor> _floors = [_plank, _wall];
  late final Image _bale, _board;

  @override
  double get endX => wallLeft + wallWidth + 260;

  @override
  List<Floor> get floors {
    if (_plank.right == 1) _place();
    return _floors;
  }

  @override
  List<(double, double)> get water => [(bankX + 20, wallLeft)];

  void _place() {
    final c = math.cos(_tilt) * halfLength;
    _plank.moveTo(
      pivotX - c,
      pivotY - math.sin(_tilt) * halfLength,
      width: 2 * c,
      slope: math.tan(_tilt),
    );
    // The plank turns about the bale; it doesn't carry the dog sideways.
    _plank.dx = 0;
  }

  @override
  void build(ObstacleKit kit) {
    _bale = kit.image('hay_bale');
    _board = kit.image('plank');
    final wall = kit.image('stone_wall');
    const h = wallRise + 24;
    _addWater(parts, kit, bankX, wallLeft + 30);
    parts
      ..add(
        Prop(
          wall,
          Vector2(wallLeft + wallWidth / 2, Course.groundY - wallRise + h - 14),
          width: wallWidth + 40,
          height: h,
          priority: 12,
        ),
      )
      ..add(
        Prop(
          _bale,
          Vector2(pivotX, Course.groundY + 10),
          height: baleRise + 14,
          width: _bale.width * (baleRise + 14) / _bale.height,
          priority: 11,
        ),
      )
      ..add(Painter(_paintPlank, priority: 13));
    _place();
  }

  @override
  void update(double dt, Dog dog) {
    // Which side the dog's weight is on, while it stands on the plank.
    final x = dog.position.x;
    final onPlank =
        dog.grounded &&
        _plank.holds(x) &&
        (_plank.topAt(x) - dog.position.y).abs() < 4;
    if (onPlank && (x - pivotX).abs() > 12) {
      final side = x > pivotX ? 1 : -1;
      if (side != _side) {
        _side = side;
        _waited = 0;
      }
    }
    final target = _side * maxTilt;
    if (_tilt != target) {
      _waited += dt;
      if (_waited >= creak) {
        final step = 2 * maxTilt / tipTime * dt;
        _tilt = _tilt < target
            ? math.min(target, _tilt + step)
            : math.max(target, _tilt - step);
      }
    }
    _place();
  }

  void _paintPlank(Canvas canvas) {
    // A little wobble while it creaks, before it tips.
    final target = _side * maxTilt;
    final wobble = _tilt != target && _waited < creak
        ? 0.025 * math.sin(_waited * 40)
        : 0.0;
    final w = halfLength * 2 + 30;
    final h = _board.height * w / _board.width;
    canvas.save();
    canvas.translate(pivotX, pivotY);
    canvas.rotate(_tilt + wobble);
    canvas.drawImageRect(
      _board,
      Rect.fromLTWH(0, 0, _board.width * 1.0, _board.height * 1.0),
      Rect.fromLTWH(-w / 2, -6, w, h),
      _imagePaint,
    );
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------

/// One floating top: drifts about [base] and bobs.
class Drifter {
  const Drifter(
    this.base, {
    required this.width,
    required this.drift,
    required this.period,
    this.phase = 0,
    this.bob = 6,
  });

  /// Centre the top drifts about, measured from the near bank.
  final double base;

  /// Width the dog can stand on.
  final double width;

  /// How far it drifts each way.
  final double drift;
  final double period;
  final double phase;
  final double bob;
}

/// Water with floating tops that drift and bob: a raft that ferries the
/// dog across, or a chain of tops to hop between as they come close.
class FloatingHops extends Obstacle {
  FloatingHops(
    super.startX, {
    required this.span,
    required this.tops,
    required this.image,
  });

  /// Width of the water, bank to bank.
  final double span;
  final List<Drifter> tops;

  /// The floating top's art, in the scene's obstacles folder.
  final String image;

  /// How far the standing surface is above the water line.
  static const rise = 18.0;

  /// How far down each floater's art its standing surface is, as a share
  /// of the art's height.
  static const _surface = {
    'raft': 0.3,
    'lily_pad': 0.35,
    'apple_crate': 0.12,
    'pool_float': 0.3,
    'sled': 0.12,
  };

  double get nearBank => startX + 120;
  double get farBank => nearBank + span;

  late final List<Floor> _floors = [
    for (final d in tops)
      Floor(
        nearBank + d.base - d.width / 2,
        nearBank + d.base + d.width / 2,
        Course.groundY - rise,
      ),
  ];

  double _t = 0;
  late final Image _img;

  @override
  double get endX => farBank + 220;

  @override
  List<Floor> get floors => _floors;

  @override
  List<(double, double)> get water => [(nearBank + 30, farBank - 30)];

  ({double cx, double top}) _at(Drifter d) {
    final a = (_t / d.period + d.phase) * 2 * math.pi;
    return (
      cx: nearBank + d.base + d.drift * math.sin(a),
      top: Course.groundY - rise + d.bob * math.sin(a * 2.3 + 1),
    );
  }

  @override
  void build(ObstacleKit kit) {
    _img = kit.image(image);
    _addWater(parts, kit, nearBank, farBank);
    parts.add(Painter(_paint, priority: 12));
    _move();
    for (final f in _floors) {
      f.dx = f.dy = 0;
    }
  }

  void _move() {
    for (final (i, d) in tops.indexed) {
      final at = _at(d);
      _floors[i].moveTo(at.cx - d.width / 2, at.top);
    }
  }

  @override
  void update(double dt, Dog dog) {
    _t += dt;
    _move();
  }

  void _paint(Canvas canvas) {
    for (final (i, d) in tops.indexed) {
      final f = _floors[i];
      final w = d.width + 60, h = _img.height * w / _img.width;
      final down = h * (_surface[image] ?? 0.3);
      canvas.drawImageRect(
        _img,
        Rect.fromLTWH(0, 0, _img.width * 1.0, _img.height * 1.0),
        Rect.fromLTWH((f.left + f.right) / 2 - w / 2, f.top - down, w, h),
        _imagePaint,
      );
    }
  }
}
