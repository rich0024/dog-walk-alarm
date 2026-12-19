import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:flutter/painting.dart' show TextStyle, FontWeight;

import 'anim_atlas.dart';
import 'course.dart';
import 'stages.dart';

/// Read by the scenery to place itself relative to the camera.
abstract interface class CameraInfo {
  double get cameraX;
  double get viewWidth;
}

class _Layer {
  _Layer(this.image, this.bottom, this.factor);

  final Image image;
  final double bottom;
  final double factor;
}

/// Sky, mountain, hills, trees and path, scrolling at different speeds.
class Backdrop extends Component {
  Backdrop(this.cam) : super(priority: 0);

  final CameraInfo cam;
  late final Image _sky;
  late final Image _mountain;
  late final List<_Layer> _layers;
  final _paint = Paint()..filterQuality = FilterQuality.medium;

  @override
  Future<void> onLoad() async {
    final i = Flame.images;
    String p(String f) => Scene.current.image('backgrounds/$f');
    _sky = await i.load(p('E1_sky.png'));
    _mountain = await i.load(p('E2_mountain.png'));
    _layers = [
      _Layer(await i.load(p('E3_far_hills_tile.png')), 840, 0.15),
      _Layer(await i.load(p('E4_mid_trees_tile.png')), 905, 0.4),
      _Layer(await i.load(p('E5_ground_tile.png')), 1080, 1.0),
    ];
  }

  @override
  void render(Canvas canvas) {
    final x0 = cam.cameraX, w = cam.viewWidth;
    final skyW = math.max(w, _sky.width.toDouble());
    canvas.drawImageRect(
        _sky,
        Rect.fromLTWH(0, 0, _sky.width.toDouble(), _sky.height.toDouble()),
        Rect.fromLTWH(x0 + (w - skyW) / 2, 0, skyW, Course.frameHeight),
        _paint);
    final mx = x0 + w * 0.62 - x0 * 0.04 - _mountain.width / 2;
    canvas.drawImage(_mountain, Offset(mx, 761 - _mountain.height.toDouble()),
        _paint);
    for (final l in _layers) {
      drawTiled(canvas, l.image, l.bottom, l.factor, x0, w, _paint);
    }
  }
}

/// Repeats [image] across the view, scrolled at [factor] of camera speed.
void drawTiled(Canvas canvas, Image image, double bottom, double factor,
    double cameraX, double viewWidth, Paint paint) {
  final tw = image.width.toDouble();
  final top = bottom - image.height;
  var x = cameraX - (cameraX * factor) % tw;
  while (x < cameraX + viewWidth) {
    canvas.drawImage(image, Offset(x, top), paint);
    x += tw;
  }
}

/// Grass in front of the dog, moving a little faster than the path.
class Foreground extends Component {
  Foreground(this.cam) : super(priority: 50);

  final CameraInfo cam;
  late final Image _image;
  final _paint = Paint();

  @override
  Future<void> onLoad() async =>
      _image = await Flame.images
          .load(Scene.current.image('backgrounds/E6_foreground_tile.png'));

  @override
  void render(Canvas canvas) => drawTiled(
      canvas, _image, 1080, 1.3, cam.cameraX, cam.viewWidth, _paint);
}

/// A few twinkling stars fixed to the sky.
class Twinkles extends Component {
  Twinkles(this.cam, this.atlas) : super(priority: 1);

  final CameraInfo cam;
  final AnimAtlas atlas;
  final _stars = <(Offset, SpriteAnimationTicker)>[];
  static const _spots = [
    Offset(0.12, 0.13), Offset(0.31, 0.22), Offset(0.48, 0.09),
    Offset(0.66, 0.19), Offset(0.83, 0.11), Offset(0.93, 0.27),
  ];

  @override
  Future<void> onLoad() async {
    for (final (i, s) in _spots.indexed) {
      final t = (await atlas.animation('star_twinkle')).createTicker();
      for (var k = 0; k < i; k++) {
        t.update(0.13);
      }
      _stars.add((s, t));
    }
  }

  @override
  void update(double dt) {
    for (final (_, t) in _stars) {
      t.update(dt * 0.6);
    }
  }

  @override
  void render(Canvas canvas) {
    for (final (s, t) in _stars) {
      t.getSprite().render(canvas,
          position: Vector2(cam.cameraX + s.dx * cam.viewWidth, s.dy * 1080),
          size: Vector2.all(36),
          anchor: Anchor.center);
    }
  }
}

/// A puddle on the path with a slow ripple on top.
class Puddle extends PositionComponent {
  Puddle(this.kind, double centerX, this.ripple)
      : super(
          position: Vector2(centerX, Course.groundY + 8),
          size: Vector2(kind.width, kind.height),
          anchor: Anchor.center,
          priority: 10,
        );

  final PuddleSize kind;
  final SpriteAnimation ripple;
  late final Sprite _sprite;
  late final SpriteAnimationTicker _ticker = ripple.createTicker();

  double get wetLeft => position.x - kind.width * Course.wetShare / 2;
  double get wetRight => position.x + kind.width * Course.wetShare / 2;

  @override
  Future<void> onLoad() async =>
      _sprite = Sprite(
          await Flame.images.load(Scene.current.image('props/${kind.file}')));

  @override
  void update(double dt) => _ticker.update(dt);

  @override
  void render(Canvas canvas) {
    _sprite.render(canvas, size: size);
    final rw = kind.width * 0.45;
    _ticker.getSprite().render(canvas,
        position: Vector2(size.x / 2, size.y / 2),
        size: Vector2(rw, rw / 5),
        anchor: Anchor.center,
        overridePaint: Paint()..color = const Color(0x99FFFFFF));
  }
}

/// A wooden post every metre with the number painted on its plate.
class MarkerPost extends PositionComponent {
  MarkerPost(this.metre, double x)
      : super(
          position: Vector2(x, Course.groundY - 12),
          size: Vector2(116, 170),
          anchor: Anchor.bottomCenter,
          priority: 5,
        );

  final int metre;
  late final Sprite _sprite;
  final _text = TextPaint(
    style: const TextStyle(
      fontFamily: 'Nunito',
      fontSize: 30,
      fontWeight: FontWeight.w800,
      color: Color(0xFF3B302B),
    ),
  );

  @override
  Future<void> onLoad() async =>
      _sprite = Sprite(await Flame.images.load('props/marker_post.png'));

  @override
  void render(Canvas canvas) {
    _sprite.render(canvas, size: size);
    _text.render(canvas, '$metre', Vector2(47, 52), anchor: Anchor.center);
  }
}

/// The lantern at the 10 m finish.
class FinishLantern extends SpriteComponent {
  FinishLantern(double x)
      : super(
          position: Vector2(x, Course.groundY - 4),
          size: Vector2(145, 330),
          anchor: Anchor.bottomCenter,
          priority: 5,
        );

  @override
  Future<void> onLoad() async =>
      sprite = Sprite(await Flame.images.load('props/finish_lantern.png'));
}

/// A one-shot effect (dust, splash) that removes itself when done.
class OneShotEffect extends SpriteAnimationComponent {
  OneShotEffect(SpriteAnimation anim, Vector2 at, Vector2 size)
      : super(
          animation: anim,
          position: at,
          size: size,
          anchor: Anchor.bottomCenter,
          priority: 30,
          removeOnFinish: true,
        );
}
