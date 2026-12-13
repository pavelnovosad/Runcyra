import SwiftUI
import WidgetKit

struct RunCyraWatchSnapshotEntry: TimelineEntry {
  let date: Date
  let recoveryScore: Int?
  let weeklyDistanceKm: Double
  let priorityLabel: String
  let summary: String
}

private enum RunCyraWatchSnapshotStore {
  static let appGroupSuite = "group.runcyra.surfaces"
  static let snapshotKey = "watch_readiness_snapshot_v1"

  static func load() -> RunCyraWatchSnapshotEntry {
    guard let defaults = UserDefaults(suiteName: appGroupSuite),
          let raw = defaults.dictionary(forKey: snapshotKey)
    else {
      return RunCyraWatchSnapshotEntry(
        date: Date(),
        recoveryScore: nil,
        weeklyDistanceKm: 0.0,
        priorityLabel: "RUNCYRA",
        summary: "Sync from iPhone"
      )
    }

    let rawScore = (raw["recoveryScore"] as? NSNumber)?.intValue ?? -1
    let score: Int? = rawScore >= 0 ? max(0, min(100, rawScore)) : nil
    let weekly = (raw["weeklyDistanceKm"] as? NSNumber)?.doubleValue ?? 0.0
    let priority = (raw["priorityLabel"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "RUNCYRA"
    let summary = (raw["summary"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Ready"
    return RunCyraWatchSnapshotEntry(
      date: Date(),
      recoveryScore: score,
      weeklyDistanceKm: weekly,
      priorityLabel: priority,
      summary: summary
    )
  }
}

struct RunCyraWatchComplicationProvider: TimelineProvider {
  func placeholder(in context: Context) -> RunCyraWatchSnapshotEntry {
    RunCyraWatchSnapshotEntry(
      date: Date(),
      recoveryScore: 84,
      weeklyDistanceKm: 42.5,
      priorityLabel: "RUNCYRA",
      summary: "Optimal readiness"
    )
  }

  func getSnapshot(
    in context: Context,
    completion: @escaping (RunCyraWatchSnapshotEntry) -> Void
  ) {
    completion(RunCyraWatchSnapshotStore.load())
  }

  func getTimeline(
    in context: Context,
    completion: @escaping (Timeline<RunCyraWatchSnapshotEntry>) -> Void
  ) {
    let entry = RunCyraWatchSnapshotStore.load()
    let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
    completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
  }
}

struct RunCyraWatchComplicationView: View {
  @Environment(\.widgetFamily) private var family
  let entry: RunCyraWatchSnapshotEntry

  private let accentCyan = Color(red: 56/255, green: 189/255, blue: 248/255)
  private let accentGreen = Color(red: 48/255, green: 209/255, blue: 88/255)

  var body: some View {
    switch family {
    case .accessoryCircular:
      Gauge(value: Double(entry.recoveryScore ?? 0), in: 0...100) {
        Image(systemName: "figure.run")
      } currentValueLabel: {
        Text(entry.recoveryScore.map { "\($0)" } ?? "—")
          .font(.system(size: 13, weight: .bold, design: .rounded))
          .monospacedDigit()
      }
      .gaugeStyle(.accessoryCircular)
      .tint(Gradient(colors: [accentCyan, accentGreen]))
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 4) {
          Image(systemName: "figure.run")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(accentCyan)
          Text(entry.priorityLabel)
            .font(.system(size: 10, weight: .heavy))
            .lineLimit(1)
        }
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(entry.recoveryScore.map { "\($0)%" } ?? "—")
            .font(.system(size: 18, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(accentGreen)
          Text(String(format: "%.1f km", entry.weeklyDistanceKm))
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
        Text(entry.summary)
          .font(.system(size: 10))
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
    case .accessoryInline:
      Text(
        "RUNCYRA \(entry.recoveryScore.map { "\($0)%" } ?? "—") • \(String(format: "%.1f km", entry.weeklyDistanceKm))"
      )
    default:
      Text(entry.recoveryScore.map { "\($0)%" } ?? "—")
    }
  }
}

struct RunCyraWatchReadinessComplication: Widget {
  let kind: String = "RunCyraWatchReadinessComplication"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: RunCyraWatchComplicationProvider()) { entry in
      if #available(watchOS 10.0, *) {
        RunCyraWatchComplicationView(entry: entry)
          .containerBackground(.fill.tertiary, for: .widget)
      } else {
        RunCyraWatchComplicationView(entry: entry)
      }
    }
    .configurationDisplayName("RUNCYRA Readiness")
    .description("Shows daily readiness and weekly running volume on your watch face.")
    .supportedFamilies([
      .accessoryCircular,
      .accessoryRectangular,
      .accessoryInline,
    ])
  }
}

@main
struct RunCyraWatchWidgetBundle: WidgetBundle {
  var body: some Widget {
    RunCyraWatchReadinessComplication()
  }
}
