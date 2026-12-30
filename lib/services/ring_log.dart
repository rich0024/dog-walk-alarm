import 'dart:io';

import 'package:flutter/foundation.dart';

/// TEMPORARY test log of the alarm's life (ring, open, walk, win, sound).
/// Written on iOS to Documents/ring_log.txt in the app's container, read
/// from the Mac with `xcrun devicectl device copy from`. Turn off with
/// [enabled] on only for a test build; it must be off in TestFlight builds.
class RingLog {
  static const enabled = false;

  static File? _file;

  static void add(String event) {
    if (!enabled) return;
    final line = '${DateTime.now().toIso8601String()} $event';
    debugPrint('[RingLog] $line');
    if (kIsWeb || !Platform.isIOS) return;
    try {
      // The app's tmp folder sits in its container, next to Documents.
      _file ??= File('${Directory.systemTemp.parent.path}/Documents/ring_log.txt');
      _file!.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
    } catch (e) {
      // Logging must never break the alarm.
      debugPrint('[RingLog] could not write: $e');
    }
  }
}
