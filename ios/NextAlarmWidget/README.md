# Next alarm widget (iOS)

The Swift code is here; the target has to be added once in Xcode.

1. Open `ios/Runner.xcworkspace`. File > New > Target > Widget Extension,
   name it `NextAlarmWidget`, untick "Include Configuration App Intent".
2. Replace the generated Swift file with `NextAlarmWidget.swift` from this
   folder (delete any extra generated files such as the Live Activity one).
3. Drag the PNGs in `dogs/` into the extension's Assets catalog. Keep the
   names (`widget_dog_bichon`, `widget_dog_pomsky`, ...).
4. Add the App Groups capability to both the Runner target and the
   `NextAlarmWidget` target, with the group `group.com.rich0024.dogWalkAlarm`
   (it must match `HomeScreenWidget.appGroup` in
   `lib/services/home_screen_widget.dart`).
5. Set the extension's deployment target to the Runner's (iOS 26).

App Groups may need the paid Apple Developer Program. Without it the app
still runs; the widget just isn't available.
