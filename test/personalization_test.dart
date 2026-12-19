import 'dart:math' as math;

import 'package:dog_walk_alarm/game/accessories.dart';
import 'package:dog_walk_alarm/game/breeds.dart';
import 'package:dog_walk_alarm/game/stages.dart';
import 'package:dog_walk_alarm/game/wardrobe.dart';
import 'package:dog_walk_alarm/services/home_screen_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('the shop trades stars for items once', () async {
    SharedPreferences.setMockInitialValues({});
    Wardrobe.reset(balance: 7);
    expect(Accessory.bandana.owned, isFalse);
    expect(await Wardrobe.buy(ShopItem.bowTie), isFalse); // costs 10
    expect(await Wardrobe.buy(ShopItem.bandana), isTrue);
    expect(Wardrobe.stars.value, 7 - ShopItem.bandana.price);
    expect(Accessory.bandana.owned, isTrue);
    expect(await Wardrobe.buy(ShopItem.bandana), isFalse); // already owned
    await Wardrobe.earn(3);
    expect(Wardrobe.stars.value, 5);
  });

  test('stages pay new best stars; alarms pay up to 6 a day', () async {
    SharedPreferences.setMockInitialValues({});
    Wardrobe.reset();
    expect(Wardrobe.stageReward(2, 0), 2);
    expect(Wardrobe.stageReward(3, 2), 1);
    expect(Wardrobe.stageReward(1, 3), 0);
    final mon = DateTime(2026, 12, 21, 7);
    expect(Wardrobe.payAlarm(3, now: mon), 3);
    expect(Wardrobe.payAlarm(2, now: mon), 2);
    expect(Wardrobe.payAlarm(3, now: mon), 1);
    expect(Wardrobe.payAlarm(3, now: mon), 0);
    expect(Wardrobe.payAlarm(3, now: mon.add(const Duration(days: 1))), 3);
    await Future<void>.delayed(Duration.zero);
    expect(Wardrobe.stars.value, 9);
    Wardrobe.reset();
  });

  test('Christmas Town needs the winter outfit, but alarms still walk', () {
    Wardrobe.reset();
    expect(Wardrobe.canWalk(Scene.christmasTown), isFalse);
    expect(Wardrobe.canWalk(Scene.pineLake), isTrue);
    expect(Stage.forAlarm('christmasTown').scene, Scene.pineLake);
    for (var i = 0; i < 30; i++) {
      expect(Stage.forAlarm(Stage.random, rng: math.Random(i)).scene,
          isNot(Scene.christmasTown));
    }
    Wardrobe.reset(items: {ShopItem.winterOutfit});
    expect(Stage.forAlarm('christmasTown').scene, Scene.christmasTown);
    Wardrobe.reset();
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
