import 'package:flame/sprite.dart';
import 'package:flame/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../game/anim_atlas.dart';

/// Plays one of the bichon animations as a normal Flutter widget.
class DogSprite extends StatefulWidget {
  const DogSprite(this.name, {super.key, required this.height, this.loop});

  final String name;
  final double height;
  final bool? loop;

  @override
  State<DogSprite> createState() => _DogSpriteState();
}

class _DogSpriteState extends State<DogSprite> {
  SpriteAnimation? _animation;
  SpriteAnimationTicker? _ticker;
  double _aspect = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(DogSprite old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name) _load();
  }

  Future<void> _load() async {
    final atlas = await AnimAtlas.load();
    final info = atlas.info[widget.name]!;
    final anim = await atlas.animation(widget.name, loop: widget.loop);
    if (!mounted) return;
    setState(() {
      _aspect = info.frameW / info.frameH;
      _animation = anim;
      _ticker = anim.createTicker();
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = Size(widget.height * _aspect, widget.height);
    final anim = _animation;
    if (anim == null) return SizedBox.fromSize(size: size);
    return SizedBox.fromSize(
      size: size,
      child: SpriteAnimationWidget(
        key: ValueKey(widget.name),
        animation: anim,
        animationTicker: _ticker!,
      ),
    );
  }
}
