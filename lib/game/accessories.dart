import 'dart:math' as math;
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

/// Something the star shop sells. Each design is a see-through sheet per
/// breed, drawn over the dog's own sheet so it moves with every frame.
/// Colour versions reuse a design's sheets ([art]) with its colours
/// turned round the colour wheel by [hue] degrees, so they cost no space.
enum Item {
  stripedTee(Slot.body, 'Red striped tee', 'Red and white, for sunny walks', 8),
  blueTee(Slot.body, 'Blue striped tee', 'Sailor stripes', 8,
      design: stripedTee, hue: 215),
  greenTee(Slot.body, 'Green striped tee', 'Fresh as spring grass', 8,
      design: stripedTee, hue: 125),
  purpleTee(Slot.body, 'Purple striped tee', 'Plum and white', 9,
      design: stripedTee, hue: 275),
  hoodie(Slot.body, 'Teal hoodie', 'Snug, with the hood down', 12),
  pinkHoodie(Slot.body, 'Pink hoodie', 'Snug and rosy', 12,
      design: hoodie, hue: 150, light: 20),
  raincoat(Slot.body, 'Yellow raincoat', 'Ready for puddles (still jump them)', 14),
  rugby(Slot.body, 'Rugby shirt', 'Navy, for the sporty pup', 10),
  hawaiian(Slot.body, 'Hawaiian shirt', 'Hibiscus for the beach walks', 14),
  fairIsle(Slot.body, 'Fair Isle sweater', 'Snowflakes and a cosy collar', 12),
  greenFairIsle(Slot.body, 'Forest Fair Isle', 'Pine green snowflakes', 12,
      design: fairIsle, hue: 130),
  blueFairIsle(Slot.body, 'Frosty Fair Isle', 'Icy blue snowflakes', 12,
      design: fairIsle, hue: 210),
  snowBoots(Slot.feet, 'Red snow boots', 'Warm paws. Opens the snowy walks', 8),
  blueBoots(Slot.feet, 'Blue snow boots', 'Warm paws. Opens the snowy walks', 8,
      design: snowBoots, hue: 220),
  greenBoots(Slot.feet, 'Green snow boots',
      'Warm paws. Opens the snowy walks', 8, design: snowBoots, hue: 125),
  yellowBoots(Slot.feet, 'Yellow snow boots',
      'Warm paws. Opens the snowy walks', 8, design: snowBoots, hue: 48, light: 45),
  pinkBoots(Slot.feet, 'Pink snow boots', 'Warm paws. Opens the snowy walks', 8,
      design: snowBoots, hue: 325, light: 40),
  bandana(Slot.neck, 'Red bandana', 'A classic, tied at the neck', 5),
  blueBandana(Slot.neck, 'Blue bandana', 'Same knot, ocean blue', 5,
      design: bandana, hue: 215),
  greenBandana(Slot.neck, 'Green bandana', 'Same knot, meadow green', 5,
      design: bandana, hue: 125),
  yellowBandana(Slot.neck, 'Sunny bandana', 'Same knot, buttercup yellow', 5,
      design: bandana, hue: 50, light: 45),
  purpleBandana(Slot.neck, 'Purple bandana', 'Same knot, violet', 5,
      design: bandana, hue: 275),
  bowTie(Slot.neck, 'Purple bow tie', 'Dapper for the morning walk', 10),
  redBowTie(Slot.neck, 'Red bow tie', 'Extra dapper', 10, design: bowTie, hue: 70),
  tealBowTie(Slot.neck, 'Teal bow tie', 'Dapper by the sea', 10,
      design: bowTie, hue: 260),
  flowers(Slot.neck, 'Flower collar', 'Pink and yellow blooms', 15),
  blueFlowers(Slot.neck, 'Bluebell collar', 'Blue and lilac blooms', 15,
      design: flowers, hue: 220),
  beanie(Slot.head, 'Pompom beanie', 'Orange knit with a fluffy top', 6),
  blueBeanie(Slot.head, 'Blue beanie', 'Navy knit with a fluffy top', 6,
      design: beanie, hue: 195),
  pinkBeanie(Slot.head, 'Pink beanie', 'Rose knit with a fluffy top', 6,
      design: beanie, hue: 310, light: 30),
  greenBeanie(Slot.head, 'Green beanie', 'Moss knit with a fluffy top', 6,
      design: beanie, hue: 95),
  purpleBeanie(Slot.head, 'Purple beanie', 'Grape knit with a fluffy top', 6,
      design: beanie, hue: 250),
  sunHat(Slot.head, 'Straw sun hat', 'Shade for sunny mornings', 10),
  partyHat(Slot.head, 'Party hat', 'Every walk is a party', 8),
  cap(Slot.head, 'Blue cap', 'Brim to the front', 8),
  redCap(Slot.head, 'Red cap', 'Brim to the front', 8, design: cap, hue: 140),
  flowerCrown(Slot.head, 'Flower crown', 'Fresh from the garden', 15),
  santaHat(Slot.head, 'Santa hat', 'Ho ho ho on four paws', 12),
  tennisBall(Slot.toy, 'Tennis ball', 'Carried proudly the whole way', 4),
  pinkBall(Slot.toy, 'Pink ball', 'Easy to find in the grass', 4,
      design: tennisBall, hue: 250),
  blueBall(Slot.toy, 'Blue ball', 'Bouncy and bright', 4,
      design: tennisBall, hue: 140),
  teddy(Slot.toy, 'Teddy bear', 'A little friend riding along', 10),
  pinkTeddy(Slot.toy, 'Pink teddy', 'A rosy friend riding along', 10,
      design: teddy, hue: 320, light: 25),
  duck(Slot.toy, 'Rubber duck', 'Squeaks at every step', 6),
  rope(Slot.toy, 'Rope toy', 'Red and blue, for tug of war', 6),
  frisbee(Slot.toy, 'Red flying disc', 'Caught it!', 8),
  blueFrisbee(Slot.toy, 'Blue flying disc', 'Caught it again!', 8,
      design: frisbee, hue: 220),
  bone(Slot.toy, 'Squeaky bone', 'Blue and very squeaky', 6),
  bunny(Slot.toy, 'Pink bunny', 'A floppy-eared friend riding along', 12);

  const Item(this.slot, this.label, this.blurb, this.price,
      {this.design, this.hue = 0, this.light = 0});

  final Slot slot;
  final String label;
  final String blurb;

  /// Stars it costs.
  final int price;

  /// The design this is a colour version of, if any.
  final Item? design;

  /// The design whose sheets this item draws.
  Item get art => design ?? this;

  /// Degrees the design's colours turn for this version, and how much
  /// lighter it is (0 to 255), for the pastel ones.
  final double hue;
  final double light;

  bool get recolored => hue != 0 || light != 0;

  /// Breeds with art for it. Every design has art for every dog now.
  Set<Breed> get breeds => Breed.values.toSet();

  bool fits(Breed b) => breeds.contains(b);

  /// The overlay for the dog's image [rel], or null when it isn't drawn
  /// there. Sleeping and waking keep everything off.
  String? overlay(String rel, Breed breed, Scene scene) {
    if (!fits(breed) || !Breed.art.contains(rel)) return null;
    if (rel == 'anim/sleep.png' || rel == 'anim/wake.png') return null;
    if (scene.art.contains(rel)) return null;
    return 'accessories/${art.name}/${breed.name}/$rel';
  }

  /// The paint that turns the design's colours into this version's.
  Paint get paint {
    final p = Paint();
    if (!recolored) return p;
    return p..colorFilter = ColorFilter.matrix(hueMatrix(hue, light));
  }

  static Item? byName(String? name) =>
      values.where((i) => i.name == name).firstOrNull;
}

/// A colour matrix that turns colours [deg] degrees round the colour wheel
/// (keeping their brightness) and adds [light] to each channel.
List<double> hueMatrix(double deg, [double light = 0]) {
  final r = deg * math.pi / 180, c = math.cos(r), s = math.sin(r);
  return [
    0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715,
    0.072 - c * 0.072 + s * 0.928, 0, light, //
    0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140,
    0.072 - c * 0.072 - s * 0.283, 0, light, //
    0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715,
    0.072 + c * 0.928 + s * 0.072, 0, light, //
    0, 0, 0, 1, 0,
  ];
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
  static Outfit inScene(Outfit o, Scene scene) {
    if (scene.needs?.slot != Slot.feet || o.containsKey(Slot.feet)) return o;
    final boots = Item.values.where((i) => i.slot == Slot.feet);
    return {
      ...o,
      Slot.feet: boots.where(Wardrobe.owns).firstOrNull ?? Item.snowBoots,
    };
  }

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
      if (outfit[s] case final Item i)
        if (i.overlay(rel, b, sc) case final String o) (o, i),
  ];
  if (overs.isEmpty) return Flame.images.load(base);
  final key = [
    base,
    for (final (o, i) in overs) i.recolored ? '$o#${i.name}' : o,
  ].join('+');
  if (Flame.images.containsKey(key)) return Flame.images.fromCache(key);
  // Two widgets can ask for the same dog at once (the menu card and the
  // picker). Build it once: adding a second copy to the cache disposes
  // the first while it is still on screen.
  // The braces matter: whenComplete waits for a future its callback
  // returns, and remove() returns this very one, so it would never finish.
  return _building[key] ??= _combine(key, base, overs).whenComplete(() {
    _building.remove(key);
  });
}

final _building = <String, Future<Image>>{};

Future<Image> _combine(
    String key, String base, List<(String, Item)> overs) async {
  final a = await Flame.images.load(base);
  final rec = PictureRecorder();
  final canvas = Canvas(rec)..drawImage(a, Offset.zero, Paint());
  for (final (o, i) in overs) {
    try {
      canvas.drawImage(await Flame.images.load(o), Offset.zero, i.paint);
    } catch (_) {
      // No overlay for this one: leave it off.
    }
  }
  final img = await rec.endRecording().toImage(a.width, a.height);
  Flame.images.add(key, img);
  return img;
}
