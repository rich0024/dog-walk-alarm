import 'package:flame_audio/flame_audio.dart';

/// The one background track, shared by every walk.
///
/// "Next stage" swaps one walk for another, and the old walk goes away only
/// after the new one has started its music. Each walk therefore starts and
/// stops the music under its own name ([start]'s owner), and a walk that no
/// longer owns it can't silence the next one.
class WalkMusic {
  WalkMusic({
    Future<void> Function(String file)? play,
    Future<void> Function()? stop,
  }) : _play = play ?? ((f) => FlameAudio.bgm.play(f, volume: 0.35)),
       _stop = stop ?? (() => FlameAudio.bgm.stop());

  static final shared = WalkMusic();

  final Future<void> Function(String file) _play;
  final Future<void> Function() _stop;

  Object? _owner;

  /// The player takes several steps to start a track, so commands run one
  /// after another instead of cutting into each other.
  Future<void> _last = Future.value();

  /// Plays [file] from the beginning, in place of whatever was playing.
  Future<void> start(Object owner, String file) {
    _owner = owner;
    return _then(() async {
      if (identical(_owner, owner)) await _play(file);
    });
  }

  /// Stops the music, unless another walk has taken it over.
  Future<void> stop(Object owner) {
    if (!identical(_owner, owner)) return Future.value();
    _owner = null;
    return _then(() async {
      if (_owner == null) await _stop();
    });
  }

  /// A failed command must not block the ones after it.
  Future<void> _then(Future<void> Function() command) =>
      _last = _last.then((_) => command()).catchError((Object _) {});
}
