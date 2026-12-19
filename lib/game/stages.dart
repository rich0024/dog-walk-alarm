import 'dart:math' as math;

import 'breeds.dart';
import 'course.dart';
import 'obstacles.dart';
import 'stretches.dart';
import 'wardrobe.dart';

/// The images a scene redraws to reskin every obstacle and the scenery.
const _reskin = {
  'backgrounds/E2_mountain.png',
  'backgrounds/E3_far_hills_tile.png',
  'backgrounds/E4_mid_trees_tile.png',
  'backgrounds/E5_ground_tile.png',
  'backgrounds/E6_foreground_tile.png',
  'obstacles/rock_ledge.png',
  'obstacles/fallen_trunk.png',
  'obstacles/groundhog_away.png',
  'obstacles/groundhog_turn.png',
  'obstacles/groundhog_look.png',
  'obstacles/groundhog_dive.png',
  'obstacles/burrow.png',
  'obstacles/frog_sit.png',
  'obstacles/frog_crouch.png',
  'obstacles/frog_leap.png',
  'obstacles/frog_land.png',
  'obstacles/pinecone.png',
  'obstacles/stump_short.png',
  'obstacles/stump_medium.png',
  'obstacles/stump_tall.png',
  'props/puddle_small.png',
  'props/puddle_medium.png',
  'props/puddle_large.png',
};

/// Cottage Garden keeps Pine Lake's frog and water puddles.
const _garden = {
  'backgrounds/E2_mountain.png',
  'backgrounds/E3_far_hills_tile.png',
  'backgrounds/E4_mid_trees_tile.png',
  'backgrounds/E5_ground_tile.png',
  'backgrounds/E6_foreground_tile.png',
  'obstacles/rock_ledge.png',
  'obstacles/fallen_trunk.png',
  'obstacles/groundhog_away.png',
  'obstacles/groundhog_turn.png',
  'obstacles/groundhog_look.png',
  'obstacles/groundhog_dive.png',
  'obstacles/burrow.png',
  'obstacles/pinecone.png',
  'obstacles/stump_short.png',
  'obstacles/stump_medium.png',
  'obstacles/stump_tall.png',
};

/// The dog's sheets and poses with its winter outfit on.
const _outfit = {
  'anim/walk.png',
  'anim/jump_small.png',
  'anim/charge.png',
  'anim/jump_big.png',
  'anim/turn.png',
  'anim/fail.png',
  'anim/shake.png',
  'anim/win.png',
  'obstacles/dog_sad.png',
  'obstacles/dog_sniff.png',
  'obstacles/dog_flop.png',
};

/// The places the dog can walk. Each has three stages.
enum Scene {
  pineLake(
    'Pine Lake Trail',
    ready: true,
    extras: ['mushroom', 'tall_rock', 'raft', 'lily_pad'],
  ),
  harvestOrchard(
    'Harvest Orchard',
    ready: true,
    music: 'music_orchard_loop',
    art: {
      ..._reskin,
      'obstacles/hay_bale.png',
      'obstacles/plank.png',
      'obstacles/stone_wall.png',
      'obstacles/apple_crate.png',
    },
    extras: ['hay_bale', 'plank', 'stone_wall', 'apple_crate'],
  ),
  christmasTown(
    'Christmas Town',
    ready: true,
    music: 'music_christmas_loop',
    art: {..._reskin, ..._outfit, 'obstacles/sled.png'},
    extras: ['sled'],
  ),
  cottageGarden(
    'Cottage Garden',
    ready: true,
    music: 'music_garden_loop',
    art: {
      ..._garden,
      'obstacles/duck_a.png',
      'obstacles/duck_b.png',
      'obstacles/duckling_a.png',
      'obstacles/duckling_b.png',
      'obstacles/sprinkler.png',
    },
    extras: ['duck_a', 'duck_b', 'duckling_a', 'duckling_b', 'sprinkler'],
  ),
  lighthouseCove(
    'Lighthouse Cove',
    ready: true,
    music: 'music_cove_loop',
    art: {..._reskin, 'obstacles/clam.png', 'obstacles/pool_float.png'},
    squirts: true,
    extras: ['pool_float'],
  );

  const Scene(
    this.label, {
    this.ready = false,
    this.music = 'music_game_loop',
    this.art = const {},
    this.squirts = false,
    this.extras = const [],
  });

  final String label;

  /// Whether its art and stages are in the app yet.
  final bool ready;

  /// The walk's music, in assets/audio/music/.
  final String music;

  /// Images this scene draws its own way, as paths under assets/images/.
  /// The rest are shared with Pine Lake. Its own copies live under
  /// `assets/images/scenes/<scene name>/`.
  final Set<String> art;

  /// Whether the timed water comes up out of the ground (clams) instead of
  /// dripping down from above.
  final bool squirts;

  /// Obstacle images only this scene uses (in obstacles/, without .png),
  /// for the obstacles only its stages have.
  final List<String> extras;

  /// What floats in this scene's hop chain.
  String get floater => switch (this) {
    pineLake => 'lily_pad',
    harvestOrchard => 'apple_crate',
    christmasTown => 'sled',
    cottageGarden => 'lily_pad',
    lighthouseCove => 'pool_float',
  };

  /// Where image [rel] comes from in this scene, for [breed] (the
  /// chosen dog by default).
  String image(String rel, [Breed? breed]) => (breed ?? Breed.current.value)
      .image(rel, art.contains(rel) ? 'scenes/$name/$rel' : null);

  /// The picture of this place on the menus, with the chosen dog in it.
  String get thumbnail {
    final b = Breed.current.value;
    return b == Breed.bichon
        ? 'assets/images/scenes/$name.jpg'
        : 'assets/images/dogs/${b.name}/scenes/$name.jpg';
  }

  /// The scene being walked. The scenery and obstacles load their
  /// images through it, so a walk is set up by setting this first.
  static Scene current = pineLake;

  static Iterable<Scene> get playable => values.where((s) => s.ready);

  /// What the dog needs from the shop to walk here, if anything. Christmas
  /// Town is snowy, so it takes the winter outfit.
  ShopItem? get needs => this == christmasTown ? ShopItem.winterOutfit : null;

  static Scene byName(String? name) => values.firstWhere(
    (s) => s.name == name && s.ready,
    orElse: () => pineLake,
  );
}

/// The three stages every scene has.
enum StageKind {
  alarm('Alarm walk', 'The quick 10 m walk that alarms use.'),
  easy('Easy walk', 'Simple hops over things on the path.'),
  hard('Hard walk', 'Every obstacle in this place.');

  const StageKind(this.label, this.blurb);

  final String label;
  final String blurb;
}

/// How long an alarm's wake-up walk is. Normal is the 10 m alarm stage.
enum WalkLength {
  short('Short', 5, [(1.8, PuddleSize.small), (3.4, PuddleSize.small)]),
  normal('Normal', 10, Course.puddles),
  long('Long', 20, [
    (2.5, PuddleSize.small),
    (5, PuddleSize.medium),
    (7.5, PuddleSize.large),
    (10.5, PuddleSize.small),
    (13, PuddleSize.medium),
    (15.5, PuddleSize.large),
    (18, PuddleSize.medium),
  ]);

  const WalkLength(this.label, this.metres, this.puddles);

  final String label;
  final double metres;

  /// Where the puddles sit, in metres from the start.
  final List<(double, PuddleSize)> puddles;

  static WalkLength byName(String? name) =>
      values.firstWhere((l) => l.name == name, orElse: () => normal);
}

/// One step of a stage layout: a puddle, or a stretch at a level.
sealed class _Step {
  const _Step();
}

class _Puddle extends _Step {
  const _Puddle(this.size);
  final PuddleSize size;
}

class _Stretch extends _Step {
  const _Stretch(this.kind, this.level);
  final Section kind;
  final int level;
}

/// A fixed walk with a finish lantern and a best time.
class Stage {
  Stage._(this.scene, this.kind, this._steps, this._seed,
      [this.length = WalkLength.normal]) {
    final last = build().lastOrNull;
    final end = last == null ? Course.startX : last.endX + 500;
    metres = kind == StageKind.alarm
        ? length.metres
        : (((end - Course.startX) / Course.ppm) / 5).ceil() * 5.0;
  }

  final Scene scene;
  final StageKind kind;
  final List<_Step> _steps;
  final int _seed;

  /// For an alarm walk, how long it is. 10 m unless the alarm says so.
  final WalkLength length;

  /// Length, in metres.
  late final double metres;

  String get id => kind == StageKind.alarm && length != WalkLength.normal
      ? '${scene.name}_${kind.name}_${length.name}'
      : '${scene.name}_${kind.name}';
  int get number => kind.index + 1;
  double get finishX => Course.startX + metres * Course.ppm;

  /// Seconds to just walk the length without stopping.
  double get _walkTime => metres * Course.ppm / Course.walkSpeed;

  /// Under this time earns 3 stars; under [parTime] earns 2. Finishing
  /// at all earns 1. Waits for drips and the groundhog are allowed for.
  double get tightTime => (_walkTime * 1.3 + _waits * 0.6).ceilToDouble();
  double get parTime => (_walkTime * 1.9 + _waits * 1.2).ceilToDouble();

  double get _waits {
    var s = 0.0;
    for (final step in _steps) {
      if (step is _Stretch) {
        s += switch (step.kind) {
          Section.drips || Section.groundhog => 3,
          Section.frogs || Section.pinecones => 1.5,
          Section.stones || Section.stumps => 2,
          Section.ducks || Section.hops || Section.raft => 3,
          Section.sprinkler || Section.seesaw => 2,
          Section.mushroom => 1,
        };
      }
    }
    return s;
  }

  int starsFor(double seconds) => seconds <= tightTime
      ? 3
      : seconds <= parTime
      ? 2
      : 1;

  /// The obstacles, laid out from the start. Every call builds the same
  /// layout, fresh.
  List<Obstacle> build() {
    if (kind == StageKind.alarm) {
      return [
        for (final (m, size) in length.puddles)
          PuddleHop(size, Course.startX + m * Course.ppm),
      ];
    }
    final stretches = Stretches(_seed, scene);
    final out = <Obstacle>[];
    // A little flat path first, to get going.
    var x = Course.startX + 3 * Course.ppm;
    for (final step in _steps) {
      switch (step) {
        case _Puddle(:final size):
          final p = PuddleHop(size, x + size.width / 2);
          out.add(p);
          x = p.endX + 520;
        case _Stretch(:final kind, :final level):
          final o = stretches.build(
            kind,
            x,
            math.min(level, Stretches.maxLevel),
          );
          out.add(o);
          x = o.endX + 760;
      }
    }
    return out;
  }

  Stage? get next {
    final list = Stage.of(scene);
    final i = list.indexOf(this);
    return i + 1 < list.length ? list[i + 1] : null;
  }

  /// The stages of [scene], in order; empty if it isn't ready yet.
  static List<Stage> of(Scene scene) => _all[scene] ?? const [];

  /// The alarm stage for an alarm's walk setting: a scene name, or
  /// [random] for any ready scene.
  static Stage forAlarm(
    String walk, {
    WalkLength length = WalkLength.normal,
    math.Random? rng,
  }) {
    // A scene the dog can't walk yet (no winter outfit) falls back to
    // Pine Lake, so the alarm always has a walk that turns it off.
    final ready = Scene.playable.where(Wardrobe.canWalk).toList();
    final named = Scene.byName(walk);
    final scene = walk == random
        ? ready[(rng ?? math.Random()).nextInt(ready.length)]
        : Wardrobe.canWalk(named)
            ? named
            : Scene.pineLake;
    if (length == WalkLength.normal) return of(scene).first;
    return Stage._(scene, StageKind.alarm, const [], 0, length);
  }

  static const random = 'random';

  static Iterable<Stage> get all => _all.values.expand((l) => l);

  static final Map<Scene, List<Stage>> _all = {
    Scene.pineLake: [
      Stage._(Scene.pineLake, StageKind.alarm, const [], 0),
      Stage._(Scene.pineLake, StageKind.easy, const [
        _Puddle(PuddleSize.small),
        _Stretch(Section.pinecones, 0),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.drips, 0),
        _Stretch(Section.mushroom, 0),
        _Stretch(Section.pinecones, 1),
        _Puddle(PuddleSize.large),
        _Stretch(Section.drips, 1),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.pinecones, 2),
        _Puddle(PuddleSize.large),
      ], 11),
      Stage._(Scene.pineLake, StageKind.hard, const [
        _Stretch(Section.pinecones, 2),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.drips, 2),
        _Stretch(Section.frogs, 2),
        _Stretch(Section.mushroom, 2),
        _Stretch(Section.stones, 2),
        _Stretch(Section.groundhog, 2),
        _Stretch(Section.raft, 2),
        _Stretch(Section.stumps, 3),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.pinecones, 4),
        _Stretch(Section.hops, 3),
        _Stretch(Section.frogs, 4),
        _Stretch(Section.drips, 4),
        _Puddle(PuddleSize.large),
        _Stretch(Section.groundhog, 4),
        _Stretch(Section.stumps, 4),
      ], 23),
    ],
    Scene.harvestOrchard: [
      Stage._(Scene.harvestOrchard, StageKind.alarm, const [], 0),
      Stage._(Scene.harvestOrchard, StageKind.easy, const [
        _Puddle(PuddleSize.small),
        _Stretch(Section.drips, 0),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.pinecones, 0),
        _Puddle(PuddleSize.small),
        _Stretch(Section.drips, 0),
        _Puddle(PuddleSize.large),
        _Stretch(Section.pinecones, 1),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.drips, 1),
        _Puddle(PuddleSize.large),
      ], 31),
      Stage._(Scene.harvestOrchard, StageKind.hard, const [
        _Stretch(Section.drips, 2),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.frogs, 2),
        _Stretch(Section.pinecones, 3),
        _Puddle(PuddleSize.large),
        _Stretch(Section.groundhog, 2),
        _Stretch(Section.stumps, 3),
        _Stretch(Section.seesaw, 2),
        _Stretch(Section.hops, 2),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.frogs, 4),
        _Stretch(Section.drips, 4),
        _Stretch(Section.pinecones, 4),
        _Puddle(PuddleSize.large),
        _Stretch(Section.groundhog, 4),
        _Stretch(Section.seesaw, 4),
        _Stretch(Section.stumps, 4),
      ], 37),
    ],
    Scene.christmasTown: [
      Stage._(Scene.christmasTown, StageKind.alarm, const [], 0),
      Stage._(Scene.christmasTown, StageKind.easy, const [
        _Puddle(PuddleSize.medium),
        _Stretch(Section.pinecones, 0),
        _Puddle(PuddleSize.small),
        _Stretch(Section.drips, 0),
        _Puddle(PuddleSize.large),
        _Stretch(Section.pinecones, 1),
        _Puddle(PuddleSize.small),
        _Stretch(Section.drips, 1),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.pinecones, 2),
        _Puddle(PuddleSize.large),
      ], 41),
      Stage._(Scene.christmasTown, StageKind.hard, const [
        _Stretch(Section.frogs, 2),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.stumps, 3),
        _Stretch(Section.drips, 2),
        _Puddle(PuddleSize.large),
        _Stretch(Section.groundhog, 2),
        _Stretch(Section.pinecones, 3),
        _Stretch(Section.hops, 2),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.drips, 4),
        _Stretch(Section.frogs, 4),
        _Stretch(Section.groundhog, 4),
        _Puddle(PuddleSize.large),
        _Stretch(Section.stumps, 4),
        _Stretch(Section.pinecones, 4),
        _Stretch(Section.stones, 4),
      ], 43),
    ],
    Scene.cottageGarden: [
      Stage._(Scene.cottageGarden, StageKind.alarm, const [], 0),
      Stage._(Scene.cottageGarden, StageKind.easy, const [
        _Puddle(PuddleSize.small),
        _Stretch(Section.pinecones, 0),
        _Puddle(PuddleSize.large),
        _Stretch(Section.drips, 0),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.pinecones, 1),
        _Puddle(PuddleSize.small),
        _Stretch(Section.sprinkler, 0),
        _Puddle(PuddleSize.large),
        _Stretch(Section.drips, 2),
        _Puddle(PuddleSize.medium),
      ], 51),
      Stage._(Scene.cottageGarden, StageKind.hard, const [
        _Stretch(Section.groundhog, 2),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.ducks, 2),
        _Stretch(Section.sprinkler, 3),
        _Puddle(PuddleSize.large),
        _Stretch(Section.frogs, 2),
        _Stretch(Section.stumps, 3),
        _Stretch(Section.pinecones, 3),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.groundhog, 4),
        _Stretch(Section.drips, 4),
        _Stretch(Section.ducks, 4),
        _Puddle(PuddleSize.large),
        _Stretch(Section.frogs, 4),
        _Stretch(Section.pinecones, 4),
        _Stretch(Section.stumps, 4),
      ], 53),
    ],
    Scene.lighthouseCove: [
      Stage._(Scene.lighthouseCove, StageKind.alarm, const [], 0),
      Stage._(Scene.lighthouseCove, StageKind.easy, const [
        _Puddle(PuddleSize.small),
        _Stretch(Section.drips, 0),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.pinecones, 0),
        _Puddle(PuddleSize.large),
        _Stretch(Section.drips, 1),
        _Puddle(PuddleSize.small),
        _Stretch(Section.pinecones, 1),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.pinecones, 2),
        _Puddle(PuddleSize.large),
      ], 61),
      Stage._(Scene.lighthouseCove, StageKind.hard, const [
        _Stretch(Section.pinecones, 2),
        _Stretch(Section.groundhog, 2),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.frogs, 2),
        _Stretch(Section.stones, 2),
        _Stretch(Section.drips, 3),
        _Puddle(PuddleSize.large),
        _Stretch(Section.stumps, 3),
        _Stretch(Section.groundhog, 4),
        _Puddle(PuddleSize.medium),
        _Stretch(Section.frogs, 4),
        _Stretch(Section.pinecones, 4),
        _Stretch(Section.hops, 4),
        _Puddle(PuddleSize.large),
        _Stretch(Section.drips, 4),
        _Stretch(Section.stumps, 4),
      ], 67),
    ],
  };
}
