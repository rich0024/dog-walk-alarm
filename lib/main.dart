import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'game/accessories.dart';
import 'game/wardrobe.dart';
import 'game/breeds.dart';
import 'services/alarm_controller.dart';
import 'services/alarm_platform.dart';
import 'services/alarm_store.dart';
import 'services/ring_log.dart';
import 'services/home_screen_widget.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  RingLog.add('app launched');
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  if (!kIsWeb) {
    // Let the in-app alarm tone and game sounds play with the ring/silent
    // switch on, and mix the game sounds with the ringing alarm.
    await AudioPlayer.global.setAudioContext(AudioContextConfig(
      respectSilence: false,
      focus: AudioContextConfigFocus.mixWithOthers,
    ).build());
    // The app may play audio in the background (a ringing alarm keeps
    // sounding after the app is left), so walk music pauses with the app.
    FlameAudio.bgm.initialize();
  }

  final controller = AlarmController(
    store: kIsWeb ? MemoryAlarmStore() : PrefsAlarmStore(),
    platform: createPlatformAlarms(),
  );
  await controller.load();
  await Breed.load();
  await Wardrobe.load();
  await Wearing.load();
  HomeScreenWidget.follow(controller);
  runApp(DogWalkApp(controller: controller));
}
