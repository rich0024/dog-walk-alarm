import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/stage_records.dart';
import 'accessories.dart';
import 'stages.dart';

/// Something the star shop sells: a thing to wear, or the winter outfit
/// that lets the dog walk the snowy stages.
enum ShopItem {
  bandana('Red bandana', 'A classic, tied at the neck', 5),
  bowTie('Purple bow tie', 'Dapper for the morning walk', 10),
  flowers('Flower collar', 'Pink and yellow blooms', 15),
  winterOutfit('Winter outfit', 'Sweater, scarf and boots for snowy walks', 8);

  const ShopItem(this.label, this.blurb, this.price);

  final String label;
  final String blurb;

  /// Stars it costs.
  final int price;

  /// What the dog wears once it's bought, or null for the winter outfit,
  /// which goes on by itself in the snow.
  Accessory? get accessory => switch (this) {
        bandana => Accessory.bandana,
        bowTie => Accessory.bowTie,
        flowers => Accessory.flowers,
        winterOutfit => null,
      };

  static ShopItem? forAccessory(Accessory a) =>
      values.where((i) => i.accessory == a).firstOrNull;
}

/// The player's stars and what they've bought with them, kept on the
/// phone. A stage pays in the stars of a better result than before; an
/// alarm walk pays its stars every morning, up to [alarmDailyMax] a day.
/// The shop takes them out.
class Wardrobe {
  Wardrobe._();

  static final stars = ValueNotifier<int>(0);
  static final owned = ValueNotifier<Set<ShopItem>>(const {});

  static const _starsKey = 'star_balance';
  static const _ownedKey = 'owned_items';
  static const _alarmDayKey = 'alarm_stars_day';
  static const _alarmKey = 'alarm_stars_today';

  /// Most stars alarm walks can pay in one day, so turning the alarm on
  /// and off again doesn't farm them.
  static const alarmDailyMax = 6;

  static String _alarmDay = '';
  static int _alarmToday = 0;

  static String _day(DateTime t) => '${t.year}-${t.month}-${t.day}';

  static bool owns(ShopItem i) => owned.value.contains(i);

  /// Whether the dog may walk [scene]: Christmas Town needs the winter
  /// outfit.
  static bool canWalk(Scene scene) =>
      scene.needs == null || owns(scene.needs!);

  /// Loads the balance. The first time, it starts from the stars already
  /// earned on the stages, so nobody loses what they had.
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final saved = p.getInt(_starsKey);
      if (saved == null) {
        stars.value = await const StageRecords().totalStars();
        await p.setInt(_starsKey, stars.value);
      } else {
        stars.value = saved;
      }
      _alarmDay = p.getString(_alarmDayKey) ?? '';
      _alarmToday = p.getInt(_alarmKey) ?? 0;
      owned.value = {
        for (final n in p.getStringList(_ownedKey) ?? const <String>[])
          ...ShopItem.values.where((i) => i.name == n),
      };
    } catch (_) {
      // Nothing saved: no stars yet, nothing bought.
    }
  }

  /// Pays [n] stars in.
  static Future<void> earn(int n) async {
    if (n <= 0) return;
    stars.value += n;
    await _save();
  }

  /// Stars a finished stage pays: only what beats the stars of its old
  /// best time ([before], 0 if it was never finished).
  static int stageReward(int stars, int before) =>
      stars > before ? stars - before : 0;

  /// Pays an alarm walk's [n] stars, keeping the day's total to
  /// [alarmDailyMax]. Returns how many were paid.
  static int payAlarm(int n, {DateTime? now}) {
    final day = _day(now ?? DateTime.now());
    if (day != _alarmDay) {
      _alarmDay = day;
      _alarmToday = 0;
    }
    final paid = n.clamp(0, alarmDailyMax - _alarmToday);
    _alarmToday += paid;
    earn(paid);
    if (paid == 0) _save();
    return paid;
  }

  /// Trades stars for [item]. Returns false if there aren't enough, or
  /// it's already owned.
  static Future<bool> buy(ShopItem item) async {
    if (owns(item) || stars.value < item.price) return false;
    stars.value -= item.price;
    owned.value = {...owned.value, item};
    await _save();
    return true;
  }

  static Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_starsKey, stars.value);
      await p.setString(_alarmDayKey, _alarmDay);
      await p.setInt(_alarmKey, _alarmToday);
      await p.setStringList(
          _ownedKey, [for (final i in owned.value) i.name]);
    } catch (_) {
      // Still holds until the app closes.
    }
  }

  @visibleForTesting
  static void reset({int balance = 0, Set<ShopItem> items = const {}}) {
    stars.value = balance;
    owned.value = items;
    _alarmDay = '';
    _alarmToday = 0;
  }
}
