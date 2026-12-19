// Home screen widget: the next alarm, with the dog asleep.
// The app writes the values through home_widget
// (lib/services/home_screen_widget.dart). Setup steps: ios/NextAlarmWidget/README.md
import SwiftUI
import WidgetKit

private let appGroup = "group.com.rich0024.dogWalkAlarm"

struct NextAlarmEntry: TimelineEntry {
  let date: Date
  let time: String
  let when: String
  let line: String
  let dog: String
}

struct NextAlarmProvider: TimelineProvider {
  private func read() -> NextAlarmEntry {
    let d = UserDefaults(suiteName: appGroup)
    return NextAlarmEntry(
      date: Date(),
      time: d?.string(forKey: "next_time") ?? "No alarm",
      when: d?.string(forKey: "next_when") ?? "Tap to set one",
      line: d?.string(forKey: "dog_line") ?? "Zzz",
      dog: d?.string(forKey: "dog") ?? "bichon")
  }

  func placeholder(in context: Context) -> NextAlarmEntry {
    NextAlarmEntry(date: Date(), time: "7:00 AM", when: "Tomorrow",
                   line: "The dog is asleep until then", dog: "bichon")
  }

  func getSnapshot(in context: Context, completion: @escaping (NextAlarmEntry) -> Void) {
    completion(read())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<NextAlarmEntry>) -> Void) {
    // The app asks for a reload whenever an alarm or the dog changes.
    completion(Timeline(entries: [read()], policy: .never))
  }
}

struct NextAlarmWidgetView: View {
  let entry: NextAlarmEntry
  private let cream = Color(red: 0.945, green: 0.910, blue: 0.847)
  private let orange = Color(red: 0.851, green: 0.510, blue: 0.310)

  var body: some View {
    HStack(spacing: 10) {
      Image("widget_dog_\(entry.dog.lowercased())")
        .resizable()
        .scaledToFit()
        .frame(maxWidth: 110)
      VStack(alignment: .leading, spacing: 2) {
        Text(entry.time).font(.system(size: 26, weight: .bold, design: .rounded))
          .foregroundColor(cream)
        Text(entry.when).font(.system(size: 14, weight: .bold, design: .rounded))
          .foregroundColor(orange)
        Text(entry.line).font(.system(size: 12, design: .rounded))
          .foregroundColor(cream.opacity(0.7)).lineLimit(1)
      }
      Spacer(minLength: 0)
    }
    .containerBackground(Color(red: 0.141, green: 0.137, blue: 0.165), for: .widget)
  }
}

@main
struct NextAlarmWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "NextAlarmWidget", provider: NextAlarmProvider()) { entry in
      NextAlarmWidgetView(entry: entry)
    }
    .configurationDisplayName("Next alarm")
    .description("Your next alarm, with your dog asleep.")
    .supportedFamilies([.systemMedium])
  }
}
