import 'dart:convert';

import 'package:flame/components.dart';
import 'package:flutter/services.dart';

import 'accessories.dart';
import 'breeds.dart';
import 'stages.dart';

/// One animation from assets/images/anim.json (written by
/// tool/import_assets.py).
class AnimInfo {
  AnimInfo.fromJson(Map<String, dynamic> j)
      : image = j['image'] as String,
        frameW = (j['frameW'] as num).toDouble(),
        frameH = (j['frameH'] as num).toDouble(),
        baseline = (j['baseline'] as num).toDouble(),
        loop = j['loop'] as bool,
        frames = [
          for (final f in j['frames'] as List)
            (
              x: (f['x'] as num).toDouble(),
              y: (f['y'] as num).toDouble(),
              seconds: (f['ms'] as num) / 1000.0,
            ),
        ];

  final String image;
  final double frameW;
  final double frameH;

  /// Pixels between the frame's bottom edge and the dog's feet.
  final double baseline;
  final bool loop;
  final List<({double x, double y, double seconds})> frames;

  double get totalSeconds => frames.fold(0, (t, f) => t + f.seconds);
}

/// All sprite animations (dog and effects), loaded on demand.
class AnimAtlas {
  AnimAtlas._(this.info);

  final Map<String, AnimInfo> info;

  static AnimAtlas? _instance;

  static Future<AnimAtlas> load() async {
    if (_instance != null) return _instance!;
    final raw = await rootBundle.loadString('assets/images/anim.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return _instance = AnimAtlas._({
      for (final e in map.entries)
        e.key: AnimInfo.fromJson(e.value as Map<String, dynamic>),
    });
  }

  /// Loads every sheet up front, so nothing hitches during the walk.
  Future<void> preload(Iterable<String> names) =>
      Future.wait([for (final n in names) dogImage(info[n]!.image)]);

  /// [breed] defaults to the chosen dog.
  Future<SpriteAnimation> animation(String name,
      {bool? loop, Breed? breed, Accessory? wear, Scene? scene}) async {
    final a = info[name]!;
    final image =
        await dogImage(a.image, breed: breed, wear: wear, scene: scene);
    final size = Vector2(a.frameW, a.frameH);
    return SpriteAnimation.variableSpriteList(
      [
        for (final f in a.frames)
          Sprite(image, srcPosition: Vector2(f.x, f.y), srcSize: size),
      ],
      stepTimes: [for (final f in a.frames) f.seconds],
      loop: loop ?? a.loop,
    );
  }

  /// Same frames played backwards (used for the left-to-right turn).
  Future<SpriteAnimation> reversed(String name) async =>
      (await animation(name, loop: false)).reversed();
}
