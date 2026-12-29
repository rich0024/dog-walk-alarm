# Dog Walk Alarm

An alarm clock you turn off by taking a white bichon on a 10 m walk.
Built with Flutter and Flame for iOS and Android.

## How it works

1. Set an alarm (time, repeat days, snooze length 5–10 min, tone).
2. When it rings you can snooze it twice.
3. To turn it off, tap **Walk the dog**, turn the phone sideways and walk
   the dog 10 m. Step in a puddle and the walk starts over; the alarm keeps
   ringing until the dog reaches the lantern.

Controls in the walk: **left / right** buttons to walk, **paw** button to
jump, and the **super jump** button (paw with arrows) for a big jump. Hold
super jump to charge it: the ring fills slowly and the dotted arc shows
where the dog will land. A moment after it is full the charge starts over.
Let go to leap. Small and medium puddles need a jump, large ones a super
jump.

The alarm list has a **Practice walk** that doesn't touch any alarm.

## Code map

| Path | What it is |
| --- | --- |
| `lib/services/alarm_controller.dart` | Alarm list, ring / snooze / walk flow. Decides "is it ringing?" from stored times. |
| `lib/services/alarm_platform.dart` | Making the phone ring when the app is closed: Android (`alarm` plugin) and iOS 26+ (AlarmKit via `flutter_alarmkit`). |
| `lib/game/` | The Flame walk: course tuning (`course.dart`), dog, scenery, rules. |
| `lib/screens/` | Portrait screens (alarm list, editor, ringing, snoozed, rotate) and the landscape walk with its HUD. |
| `assets/` | Art and audio copied from the project's asset pack by `tool/import_assets.py`. |

## Ringing when the app is closed

**Android** uses `AlarmManager.setAlarmClock` through the
[`alarm`](https://pub.dev/packages/alarm) plugin. It rings from a foreground
service and opens the app over the lock screen. The notification has no Stop
button and swiping it away doesn't stop the ringing, so the walk is the only
way out. The app asks for notification and exact-alarm permission when the
first alarm is added.

**iOS** needs iOS 26 or later and uses Apple's AlarmKit through
[`flutter_alarmkit`](https://pub.dev/packages/flutter_alarmkit), which rings
through silent mode and Focus even if the app was closed. AlarmKit always shows
a system Stop button, so every alarm is armed with a chain of follow-up alarms
every 2 minutes for 30 minutes. Stopping one on the lock screen only buys a
short break; finishing the walk cancels the rest. When the app is open on the
ringing screen it silences the system alert and plays the tone itself.

### One-time iOS setup (needs a Mac with Xcode 26)

AlarmKit's Live Activity needs a Widget Extension target, which only Xcode
can create:

1. `flutter pub get`, then open `ios/Runner.xcworkspace` in Xcode.
2. **File > New > Target > Widget Extension**, name it exactly
   `AlarmkitWidget`, tick only **Live Activity**, Finish, Activate.
3. Quit Xcode and run `dart run flutter_alarmkit:setup`, then
   `dart run flutter_alarmkit:setup --doctor` to check.
   Then run `git checkout ios/Runner/Info.plist`: the setup script adds
   `NSBonjourServices` and `NSLocalNetworkUsageDescription` back, but the app
   never uses the local network and App Review can reject the request. The
   doctor lists those two keys as missing, which is fine.
4. Set your signing team for both targets and `flutter run`.

The widget source files in `ios/AlarmkitWidget/` and the `Info.plist` keys are
already in the repo.

## Running

```sh
flutter pub get
flutter run            # phone or simulator
flutter test           # alarm logic and course tuning
flutter run -d chrome  # quick look at the screens and the walk (no real alarms)
```

`tool/build_web_preview.sh` builds a shareable browser preview into
`build/web_preview`: the app inside a phone frame with a "Turn phone sideways"
button (alarms only ring while the page is open).

In the browser preview, use the arrow keys to walk and Space to jump (hold
Shift, S or the down arrow to charge a super jump).

## Updating the art

```sh
python3 tool/import_assets.py /path/to/project-files/assets
```

This scales and re-packs the dog sheets, writes `assets/images/anim.json`, and
copies backgrounds, props, UI, fonts and audio.
