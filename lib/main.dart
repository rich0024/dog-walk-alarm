import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'game/breeds.dart';
import 'services/alarm_controller.dart';
import 'services/alarm_platform.dart';
import 'services/alarm_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  if (!kIsWeb) {
    // Let the in-app alarm tone and game sounds play with the ring/silent
    // switch on, and mix the game sounds with the ringing alarm.
    await AudioPlayer.global.setAudioContext(AudioContextConfig(
      respectSilence: false,
      focus: AudioContextConfigFocus.mixWithOthers,
    ).build());
  }

  final controller = AlarmController(
    store: kIsWeb ? MemoryAlarmStore() : PrefsAlarmStore(),
    platform: createPlatformAlarms(),
  );
  await controller.load();
  await Breed.load();
  runApp(DogWalkApp(controller: controller));
}
