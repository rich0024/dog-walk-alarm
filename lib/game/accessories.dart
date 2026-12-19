import 'dart:ui';

import 'package:flame/flame.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'breeds.dart';
import 'stages.dart';
import 'wardrobe.dart';

/// Where on the dog an item goes. The dog wears one item per slot, and
/// they stack, drawn in this order (a toy on the back goes over a
/// sweater, a hat over a bandana).
enum Slot {
  body('Clothes'),
  feet('Boots'),
  neck('Neck'),
  head('Hats'),
  toy('Toys');

  const Slot(this.label);
  final String label;
}

/// Something the star shop sells. Each one is a see-through sheet per
/// breed, drawn over the dog's own sheet so it moves with every frame.
enum Item {
  stripedTee(Slot.body, 'Striped tee', 'Red and white, for sunny walks', 8),
  fairIsle(Slot.body, 'Fair Isle sweater', 'Snowflakes and a cosy collar', 12),
  snowBoots(Slot.feet, 'Snow boots', 'Warm paws. Opens the snowy walks', 8),
  bandana(Slot.neck, 'Red bandana', 'A classic, tied at the neck', 5),
  blueBandana(Slot.neck, 'Blue bandana', 'Same knot, ocean blue', 5),
  bowTie(Slot.neck, 'Purple bow tie', 'Dapper for the morning walk', 10),
  flowers(Slot.neck, 'Flower collar', 'Pink and yellow blooms', 15),
  beanie(Slot.head, 'Pompom beanie', 'Orange knit with a fluffy top', 6),
  tennisBall(Slot.toy, 'Tennis ball', 'Carried proudly the whole way', 4),
  teddy(Slot.toy, 'Teddy bear', 'A little friend riding along', 10);

  const Item(this.slot, this.label, this.blurb, this.price);

  final Slot slot;
  final String label;
  final String blurb;

  /// Stars it costs.
  final int price;

  /// Breeds with art for it so far. Items made since the first set start
  /// on the bichon and reach the other dogs as their art is made.
  Set<Breed> get breeds => switch (this) {
        bandana || blueBandana || bowTie || flowers => Breed.values.toSet(),
        _ => const {Breed.bichon},
      };

  bool fits(Breed b) => breeds.contains(b);

  /// The overlay for the dog's image [rel], or null when it isn't drawn
  /// there. Sleeping and waking keep everything off.
  String? overlay(String rel, Breed breed, Scene scene) {
    if (!fits(breed) || !Breed.art.contains(rel)) return null;
    if (rel == 'anim/sleep.png' || rel == 'anim/wake.png') return null;
    if (scene.art.contains(rel)) return null;
    return 'accessories/$name/${breed.name}/$rel';
  }

  static Item? byName(String? name) =>
      values.where((i) => i.name == name).firstOrNull;
}

/// What the dog wears: at most one item per slot.
typedef Outfit = Map<Slot, Item>;

/// The dog's outfit, everywhere in the app.
class Wearing {
  Wearing._();

  static final current = ValueNotifier<Outfit>(const {});

  static const _key = 'dog_outfit';
  static const _oldKey = 'dog_accessory';

  static bool wears(Item i) => current.value[i.slot] == i;

  /// What the dog has on in [scene]. Snowy walks always add the snow
  /// boots, which the dog must own to walk there.
  static Outfit inScene(Outfit o, Scene scene) =>
      scene.needs == Item.snowBoots ? {...o, Slot.feet: Item.snowBoots} : o;

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final names = p.getStringList(_key) ??
          [if (p.getString(_oldKey) case final String n) n];
      current.value = {
        for (final n in names)
          if (Item.byName(n) case final Item i when Wardrobe.owns(i)) i.slot: i,
      };
    } catch (_) {
      // Nothing saved: the dog wears nothing.
    }
  }

  /// Puts [i] on, replacing whatever was in its slot.
  static Future<void> putOn(Item i) => _set({...current.value, i.slot: i});

  static Future<void> takeOff(Item i) =>
      _set({...current.value}..removeWhere((_, v) => v == i));

  static Future<void> _set(Outfit o) async {
    current.value = o;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_key, [for (final i in o.values) i.name]);
    } catch (_) {
      // The outfit still holds until the app closes.
    }
  }
}

/// The dog's image [rel] in the current scene, with what it wears drawn
/// on. [wear] and [scene] try something else on, for the shop preview.
/// Combined images are cached like any other.
Future<Image> dogImage(String rel,
    {Breed? breed, Outfit? wear, Scene? scene}) async {
  final b = breed ?? Breed.current.value;
  final sc = scene ?? Scene.current;
  final base = sc.image(rel, b);
  final outfit = Wearing.inScene(wear ?? Wearing.current.value, sc);
  final overs = [
    for (final s in Slot.values)
      if (outfit[s]?.overlay(rel, b, sc) case final String o) o,
  ];
  if (overs.isEmpty) return Flame.images.load(base);
  final key = [base, ...overs].join('+');
  if (Flame.images.containsKey(key)) return Flame.images.fromCache(key);
  final a = await Flame.images.load(base);
  final rec = PictureRecorder();
  final canvas = Canvas(rec)..drawImage(a, Offset.zero, Paint());
  for (final o in overs) {
    try {
      canvas.drawImage(await Flame.images.load(o), Offset.zero, Paint());
    } catch (_) {
      // No overlay for this one: leave it off.
    }
  }
  final img = await rec.endRecording().toImage(a.width, a.height);
  Flame.images.add(key, img);
  return img;
}
