import 'package:shared_preferences/shared_preferences.dart';

import '../game/stages.dart';

/// Best finishing times per stage, in seconds, kept on the phone.
class StageRecords {
  const StageRecords();

  static String _key(Stage s) => 'best_time_${s.id}';

  /// The best time for [stage], or null if it was never finished.
  Future<double?> best(Stage stage) async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getDouble(_key(stage));
    } catch (_) {
      return null;
    }
  }

  /// Best times for every stage that has one.
  Future<Map<String, double>> all() async {
    final out = <String, double>{};
    for (final s in Stage.all) {
      final t = await best(s);
      if (t != null) out[s.id] = t;
    }
    return out;
  }

  /// Stars earned over every stage, which unlock what the dog wears.
  Future<int> totalStars() async {
    var n = 0;
    for (final s in Stage.all) {
      final t = await best(s);
      if (t != null) n += s.starsFor(t);
    }
    return n;
  }

  /// Saves [seconds] if it beats the stored time. Returns whether it did.
  Future<bool> save(Stage stage, double seconds) async {
    try {
      final p = await SharedPreferences.getInstance();
      final old = p.getDouble(_key(stage));
      if (old != null && old <= seconds) return false;
      await p.setDouble(_key(stage), seconds);
      return true;
    } catch (_) {
      // Not being able to save a time shouldn't spoil the walk.
      return false;
    }
  }
}
