import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The dogs a player can walk. They all play the same: same size, same
/// jumps, same hitbox. Only the art changes.
enum Breed {
  bichon('Bichon', 'White and fluffy'),
  pomsky('Chocolate pomsky', 'One blue eye, one brown'),
  villageDog('Korean village dog', 'Cream coat, curly tail');

  const Breed(this.label, this.blurb);

  final String label;
  final String blurb;

  /// The dog's own sheets and poses, as paths under assets/images/.
  /// Effects in anim/ (dust, splash, ripple, stars) are shared by all.
  static const art = {
    'anim/walk.png',
    'anim/jump_small.png',
    'anim/charge.png',
    'anim/jump_big.png',
    'anim/turn.png',
    'anim/fail.png',
    'anim/shake.png',
    'anim/win.png',
    'anim/sleep.png',
    'anim/wake.png',
    'obstacles/dog_sad.png',
    'obstacles/dog_sniff.png',
    'obstacles/dog_flop.png',
  };

  /// Where this dog's copy of [rel] lives. [scenePath] is the scene's own
  /// path for it (an outfit), or null when the scene shares it. The
  /// bichon's art is the original, so it keeps the existing paths.
  String image(String rel, String? scenePath) {
    if (this == bichon || !art.contains(rel)) return scenePath ?? rel;
    return scenePath == null ? 'dogs/$name/$rel' : 'dogs/$name/$scenePath';
  }

  /// The dog being walked, everywhere in the app. Widgets that draw the
  /// dog listen to it so a new pick shows straight away.
  static final current = ValueNotifier<Breed>(bichon);

  static const _key = 'dog_breed';

  static Breed byName(String? name) =>
      values.firstWhere((b) => b.name == name, orElse: () => bichon);

  /// Reads the saved pick. Called once before the app starts.
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      current.value = byName(p.getString(_key));
    } catch (_) {
      // No saved pick: keep the bichon.
    }
  }

  static Future<void> choose(Breed b) async {
    current.value = b;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, b.name);
    } catch (_) {
      // The pick still holds until the app closes.
    }
  }
}
