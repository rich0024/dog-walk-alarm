import 'package:material_ui/material_ui.dart';

/// The dusk mountain scene, laid out on a 1080 x 1920 portrait canvas and
/// scaled to cover the screen. [dog] is placed with its feet on the path.
class SceneBackground extends StatelessWidget {
  const SceneBackground({
    super.key,
    this.dog,
    this.dogHeight = 520,
    this.dogFeetY = 895 + _shift,
    this.child,
  });

  final Widget? dog;

  /// Height of the dog widget on the 1080 x 1920 canvas.
  final double dogHeight;

  /// Where the dog's paws go on the 1080 x 1920 canvas. Defaults to the path.
  final double dogFeetY;
  final Widget? child;

  static const _w = 1080.0;
  static const _h = 1920.0;

  /// The landscape layers were drawn for a 1080-tall frame; in portrait they
  /// sit this much lower.
  static const _shift = _h - 1080.0;

  Widget _layer(
    String file,
    double width,
    double height,
    double bottom, {
    double centerX = _w / 2,
  }) => Positioned(
    left: centerX - width / 2,
    top: bottom + _shift - height,
    width: width,
    height: height,
    child: Image.asset(
      'assets/images/backgrounds/$file',
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF3A3236)),
        ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: _w,
              height: _h,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: (_w - 3926) / 2,
                    top: 0,
                    width: 3926,
                    height: _h,
                    child: Image.asset(
                      'assets/images/backgrounds/E1_sky.png',
                      fit: BoxFit.fill,
                    ),
                  ),
                  _layer('E2_mountain.png', 1500, 316, 761, centerX: 700),
                  _layer('E3_far_hills_tile.png', 2834, 430, 840),
                  _layer('E4_mid_trees_tile.png', 1882, 420, 905),
                  _layer('E5_ground_tile.png', 1967, 230, 1080),
                  if (dog != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: dogFeetY - dogHeight * 0.92,
                      height: dogHeight,
                      child: Center(child: dog),
                    ),
                  _layer('E6_foreground_tile.png', 1551, 260, 1080),
                ],
              ),
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}
