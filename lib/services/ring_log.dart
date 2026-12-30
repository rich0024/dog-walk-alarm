import 'dart:io';

import 'package:flutter/foundation.dart';

/// TEMPORARY test log of the alarm's life (ring, open, walk, win, sound).
/// Written on iOS to Documents/ring_log.txt in the app's container, read
/// from the Mac with `xcrun devicectl device copy from`. Turn off with
/// [enabled] (or drop this commit) before a TestFlight build.
class RingLog {
  static const enabled = true;

  static File? _file;

  static void add(String event) {
    if (!enabled) return;
    final line = '${DateTime.now().toIso8601String()} $event';
    debugPrint('[RingLog] $line');
    if (kIsWeb || !Platform.isIOS) return;
    try {
      _file ??= File('${Platform.environment['HOME']}/Documents/ring_log.txt');
      _file!.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
    } catch (_) {
      // Logging must never break the alarm.
    }
  }
}
