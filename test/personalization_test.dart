import 'dart:io';
import 'dart:math' as math;

import 'package:dog_walk_alarm/game/accessories.dart';
import 'package:dog_walk_alarm/game/breeds.dart';
import 'package:dog_walk_alarm/game/stages.dart';
import 'package:dog_walk_alarm/game/wardrobe.dart';
import 'package:dog_walk_alarm/services/home_screen_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every dog has all its art, in the app and in the widgets', () {
    final bundled = File('pubspec.yaml').readAsLinesSync().toSet();
    final missing = <String>[];
    void need(String path, {bool asset = true}) {
      final dir = path.substring(0, path.lastIndexOf('/') + 1);
      if (!File(path).existsSync()) missing.add(path);
      if (asset && !bundled.contains('    - $dir')) missing.add('pubspec $dir');
    }

    for (final b in Breed.values) {
      for (final rel in Breed.art) {
        need('assets/images/${b.image(rel, null)}');
        for (final i in Item.values) {
          final o = i.overlay(rel, b, Scene.pineLake);
          if (o != null) need('assets/images/$o');
        }
      }
      for (final s in Scene.values) {
        need('assets/images/${b == Breed.bichon ? '' : 'dogs/${b.name}/'}'
            'scenes/${s.name}.jpg');
      }
      final pic = 'widget_dog_${b.name.toLowerCase()}';
      need('android/app/src/main/res/drawable/$pic.png', asset: false);
      for (final w in ['AlarmkitWidget', 'NextAlarmWidget']) {
        need('ios/$w/Assets.xcassets/$pic.imageset/$pic.png', asset: false);
      }
    }
    expect(missing, isEmpty);
  });

  testWidgets('a dressed dog loads the first time it is asked for',
      (tester) async {
    for (final b in [Breed.bichon, Breed.shibaInu, Breed.yorkie]) {
      final img = await tester.runAsync(() => dogImage('anim/walk.png',
              breed: b,
              wear: {Slot.head: Item.sunHat, Slot.toy: Item.teddy},
              scene: Scene.pineLake)
          .timeout(const Duration(seconds: 5)));
      expect(img?.width, 2048);
    }
  });

  test('the shop trades stars for items once', () async {
    SharedPreferences.setMockInitialValues({});
    Wardrobe.reset(balance: 7);
    expect(Wardrobe.owns(Item.bandana), isFalse);
    expect(await Wardrobe.buy(Item.bowTie), isFalse); // costs 10
    expect(await Wardrobe.buy(Item.bandana), isTrue);
    expect(Wardrobe.stars.value, 7 - Item.bandana.price);
    expect(Wardrobe.owns(Item.bandana), isTrue);
    expect(await Wardrobe.buy(Item.bandana), isFalse); // already owned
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
    Wardrobe.reset(items: {Item.snowBoots});
    expect(Stage.forAlarm('christmasTown').scene, Scene.christmasTown);
    Wardrobe.reset();
  });

  test('item overlays cover the dog sheets but not sleep or wake', () {
    const s = Scene.pineLake;
    expect(Item.bandana.overlay('anim/walk.png', Breed.corgi, s),
        'accessories/bandana/corgi/anim/walk.png');
    expect(Item.bandana.overlay('anim/sleep.png', Breed.corgi, s), isNull);
    expect(Item.teddy.overlay('anim/walk.png', Breed.bichon, s),
        'accessories/teddy/bichon/anim/walk.png');
  });

  test('one item per slot, and snowy walks add the boots', () {
    final o = <Slot, Item>{Slot.neck: Item.bandana, Slot.toy: Item.teddy};
    expect({...o, Item.bowTie.slot: Item.bowTie}[Slot.neck], Item.bowTie);
    expect(Wearing.inScene(o, Scene.christmasTown)[Slot.feet], Item.snowBoots);
    expect(Wearing.inScene(o, Scene.pineLake).containsKey(Slot.feet), isFalse);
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
