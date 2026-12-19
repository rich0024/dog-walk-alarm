import 'dart:ui';

import 'package:flame/flame.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'breeds.dart';
import 'stages.dart';

/// Things the dog can wear, unlocked by stars earned on the stages. Each
/// one is a see-through sheet per breed, drawn over the dog's own sheet,
/// so it moves with every frame. Scenes with an outfit (Christmas Town)
/// leave it off.
enum Accessory {
  none('Nothing', 0),
  bandana('Red bandana', 3),
  bowTie('Purple bow tie', 12),
  flowers('Flower collar', 24);

  const Accessory(this.label, this.stars);

  final String label;

  /// Stars needed, over all the stages, to wear it.
  final int stars;

  bool unlockedWith(int total) => total >= stars;

  /// The overlay for the dog's image [rel], or null when nothing is
  /// drawn over it. Sleeping and waking keep the collar off.
  String? overlay(String rel, Breed breed, Scene scene) {
    if (this == none) return null;
    if (!Breed.art.contains(rel)) return null;
    if (rel == 'anim/sleep.png' || rel == 'anim/wake.png') return null;
    if (scene.art.contains(rel)) return null;
    return 'accessories/$name/${breed.name}/$rel';
  }

  /// What the dog wears, everywhere in the app.
  static final current = ValueNotifier<Accessory>(none);

  static const _key = 'dog_accessory';

  static Accessory byName(String? name) =>
      values.firstWhere((a) => a.name == name, orElse: () => none);

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      current.value = byName(p.getString(_key));
    } catch (_) {
      // Nothing saved: the dog wears nothing.
    }
  }

  static Future<void> choose(Accessory a) async {
    current.value = a;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, a.name);
    } catch (_) {
      // The pick still holds until the app closes.
    }
  }
}

/// The dog's image [rel] in the current scene, with what it wears drawn
/// on. Combined images are cached like any other.
Future<Image> dogImage(String rel, {Breed? breed}) async {
  final b = breed ?? Breed.current.value;
  final scene = Scene.current;
  final base = scene.image(rel, b);
  final over = Accessory.current.value.overlay(rel, b, scene);
  if (over == null) return Flame.images.load(base);
  final key = '$base+$over';
  if (Flame.images.containsKey(key)) return Flame.images.fromCache(key);
  final a = await Flame.images.load(base);
  final Image o;
  try {
    o = await Flame.images.load(over);
  } catch (_) {
    return a; // No overlay for this one: show the dog as it is.
  }
  final rec = PictureRecorder();
  Canvas(rec)
    ..drawImage(a, Offset.zero, Paint())
    ..drawImage(o, Offset.zero, Paint());
  final img = await rec.endRecording().toImage(a.width, a.height);
  Flame.images.add(key, img);
  return img;
}
