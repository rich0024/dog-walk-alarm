import 'package:shared_preferences/shared_preferences.dart';

/// The longest walk so far, in metres, kept on the phone.
class BestWalk {
  const BestWalk();

  static const _key = 'best_walk_m';

  Future<double> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getDouble(_key) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> save(double metres) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (metres > (p.getDouble(_key) ?? 0)) await p.setDouble(_key, metres);
    } catch (_) {
      // Not being able to save a score shouldn't spoil the walk.
    }
  }
}
