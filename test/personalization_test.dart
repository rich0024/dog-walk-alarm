import 'package:dog_walk_alarm/game/accessories.dart';
import 'package:dog_walk_alarm/game/breeds.dart';
import 'package:dog_walk_alarm/game/stages.dart';
import 'package:dog_walk_alarm/services/home_screen_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accessories unlock at their star counts', () {
    expect(Accessory.none.unlockedWith(0), isTrue);
    expect(Accessory.bandana.unlockedWith(2), isFalse);
    expect(Accessory.bandana.unlockedWith(3), isTrue);
    expect(Accessory.flowers.unlockedWith(23), isFalse);
    expect(Accessory.flowers.unlockedWith(45), isTrue);
  });

  test('accessory overlays cover the dog sheets but not sleep or wake', () {
    const s = Scene.pineLake;
    expect(Accessory.bandana.overlay('anim/walk.png', Breed.corgi, s),
        'accessories/bandana/corgi/anim/walk.png');
    expect(Accessory.bandana.overlay('anim/sleep.png', Breed.corgi, s), isNull);
    expect(Accessory.none.overlay('anim/walk.png', Breed.corgi, s), isNull);
  });

  test('Christmas outfit frames get no accessory overlay', () {
    final rel = Scene.christmasTown.art.firstWhere((r) => r.startsWith('anim/'),
        orElse: () => '');
    if (rel.isEmpty) return;
    expect(Accessory.bowTie.overlay(rel, Breed.bichon, Scene.christmasTown),
        isNull);
  });

  test('widget text names the day and the dog', () {
    Breed.dogName.value = 'Mochi';
    final now = DateTime(2026, 12, 19, 22);
    final t = HomeScreenWidget.texts(DateTime(2026, 12, 20, 7), now);
    expect(t.when, 'Tomorrow');
    expect(t.time, '7:00 AM');
    expect(t.line, 'Mochi is asleep until then');
    expect(HomeScreenWidget.texts(null, now).time, 'No alarm');
    Breed.dogName.value = '';
  });

  test('dog art paths use the breed folder', () {
    expect(Breed.corgi.image('anim/walk.png', null), 'dogs/corgi/anim/walk.png');
    expect(Breed.bichon.image('anim/walk.png', null), 'anim/walk.png');
  });

  test('walk lengths keep every puddle before the finish', () {
    for (final l in WalkLength.values) {
      for (final (at, _) in l.puddles) {
        expect(at, lessThan(l.metres - 0.5), reason: l.name);
      }
    }
    expect(WalkLength.byName('nope'), WalkLength.normal);
  });
}
