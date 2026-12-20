/// Tuning for the walk. World units are pixels of a 1080-tall landscape
/// frame, the size the art was drawn for.
abstract final class Course {
  static const double frameHeight = 1080;

  /// The line the dog's paws stand on.
  static const double groundY = 895;

  /// Pixels per metre. 10 m is a bit under two screen widths.
  static const double ppm = 360;
  static const double meters = 10;
  static const double startX = 700;
  static const double finishX = startX + meters * ppm;
  static const double backLimitX = 140;

  // Dog movement, in px/s and px/s².
  static const double walkSpeed = 340;
  static const double gravity = 2800;
  static const double smallJumpUp = 1120;
  static const double smallJumpForward = 480;
  static const double bigJumpUpMin = 1100;
  static const double bigJumpUpExtra = 500;
  static const double bigJumpForwardMin = 480;
  static const double bigJumpForwardExtra = 320;

  /// Seconds the super jump button takes to charge from its lowest to its
  /// highest power. Slow on purpose, so the player can pick a distance.
  static const double superChargeTime = 1.6;

  /// Seconds the charge stays at full power before it starts over.
  static const double superHoldAtMax = 0.45;

  /// Power of a super jump that is let go straight away.
  static const double superMinPower = 0.2;

  /// Super jump power after [held] seconds of holding: it climbs slowly,
  /// waits a moment at full power, then drops back and climbs again.
  static double superPower(double held) {
    const cycle = superChargeTime + superHoldAtMax;
    final t = held % cycle;
    if (t >= superChargeTime) return 1;
    return superMinPower + (1 - superMinPower) * t / superChargeTime;
  }

  /// Half-width of the paws that must stay out of the water.
  static const double pawHalfWidth = 25;

  /// The wet part of a puddle, as a share of its sprite width.
  static const double wetShare = 0.65;

  /// The dog sheets are half-size exports of 512 px frames, drawn 240 px
  /// tall in a 1080 frame.
  static const double dogScale = 240 / 256;

  /// Puddles along the path: (metre mark of the centre, size).
  /// Three puddles, one of each size, spaced out so a sleepy player has
  /// time to see each one coming.
  static const puddles = <(double, PuddleSize)>[
    (2.5, PuddleSize.small),
    (5.0, PuddleSize.medium),
    (7.5, PuddleSize.large),
  ];
}

enum PuddleSize {
  small('puddle_small.png', 260, 39),
  medium('puddle_medium.png', 420, 72),
  large('puddle_large.png', 620, 61);

  const PuddleSize(this.file, this.width, this.height);

  final String file;
  final double width;
  final double height;
}
