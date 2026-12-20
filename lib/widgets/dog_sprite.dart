import 'package:flame/sprite.dart';
import 'package:flutter/foundation.dart';
import 'package:flame/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../game/accessories.dart';
import '../game/anim_atlas.dart';
import '../game/breeds.dart';
import '../game/stages.dart';

/// Plays one of the dog's animations as a normal Flutter widget. Shows
/// the chosen dog, and swaps when the choice changes, unless [breed] is
/// given.
class DogSprite extends StatefulWidget {
  const DogSprite(this.name,
      {super.key,
      required this.height,
      this.loop,
      this.breed,
      this.wear,
      this.scene});

  final String name;
  final double height;
  final bool? loop;
  final Breed? breed;

  /// Tries this on instead of what the dog wears (the shop preview).
  final Outfit? wear;

  /// Dresses the dog for this scene (the winter outfit preview).
  final Scene? scene;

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
    Breed.current.addListener(_onBreed);
    Wearing.current.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Breed.current.removeListener(_onBreed);
    Wearing.current.removeListener(_load);
    super.dispose();
  }

  void _onBreed() {
    if (widget.breed == null) _load();
  }

  Breed get _breed => widget.breed ?? Breed.current.value;
  Outfit get _wear => widget.wear ?? Wearing.current.value;

  @override
  void didUpdateWidget(DogSprite old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name ||
        old.breed != widget.breed ||
        !mapEquals(old.wear, widget.wear) ||
        old.scene != widget.scene) {
      _load();
    }
  }

  Future<void> _load() async {
    final breed = _breed;
    final wear = _wear;
    final atlas = await AnimAtlas.load();
    final info = atlas.info[widget.name]!;
    final anim =
        await atlas.animation(widget.name,
            loop: widget.loop, breed: breed, wear: wear, scene: widget.scene);
    if (breed != _breed || !mapEquals(wear, _wear)) return;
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
        key: ValueKey(
            '${_breed.name}/${_wear.values.map((i) => i.name).join(',')}/${widget.scene?.name}/${widget.name}'),
        animation: anim,
        animationTicker: _ticker!,
      ),
    );
  }
}
