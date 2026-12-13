import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#if canImport(AppIntents)
import AppIntents
#endif

private extension View {
  @ViewBuilder
  func runCyraWidgetBackground<Background: View>(_ background: Background) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) {
        background
      }
    } else {
      self.background(background)
    }
  }
}

private extension WidgetConfiguration {
  func runCyraContentMarginsDisabledIfAvailable() -> some WidgetConfiguration {
    if #available(iOS 17.0, *) {
      return contentMarginsDisabled()
    } else {
      return self
    }
  }
}

// MARK: - RunCyra Widget Timeline Entry

public struct RunCyraTimelineEntry: TimelineEntry {
  public let date: Date
  public let athleteName: String
  public let primaryMetric: String
  public let secondaryMetric: String
  public let summary: String
  public let priorityLabel: String
  public let recoveryScore: Int?
  public let weeklyVolumes: [Double]
  public let hasLiveData: Bool
  public let isPlaceholder: Bool

  public init(
    date: Date,
    athleteName: String = "Běžec",
    primaryMetric: String = "— km",
    secondaryMetric: String = "Čeká na data",
    summary: String = "Otevři RUNCYRA pro synchronizaci",
    priorityLabel: String = "ČEKÁ NA DATA",
    recoveryScore: Int? = nil,
    weeklyVolumes: [Double] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    hasLiveData: Bool = false,
    isPlaceholder: Bool = false
  ) {
    self.date = date
    self.athleteName = athleteName
    self.primaryMetric = primaryMetric
    self.secondaryMetric = secondaryMetric
    self.summary = summary
    self.priorityLabel = priorityLabel
    self.recoveryScore = recoveryScore
    self.weeklyVolumes = weeklyVolumes
    self.hasLiveData = hasLiveData
    self.isPlaceholder = isPlaceholder
  }
}

// MARK: - Timeline Provider

public struct RunCyraTimelineProvider: TimelineProvider {
  public init() {}

  private let appGroupId = RunCyraSharedConstants.appGroupId
  private let payloadKey = RunCyraSharedConstants.surfacePayloadKey

  public func placeholder(in context: Context) -> RunCyraTimelineEntry {
    RunCyraTimelineEntry(
      date: Date(),
      primaryMetric: "— km",
      secondaryMetric: "Tempo --:-- /km",
      summary: "Synchronizace s RUNCYRA",
      priorityLabel: "PŘIPRAVENO",
      recoveryScore: 75,
      weeklyVolumes: [5.0, 8.0, 4.0, 10.0, 6.0, 12.0, 0.0],
      hasLiveData: false,
      isPlaceholder: true
    )
  }

  public func getSnapshot(in context: Context, completion: @escaping (RunCyraTimelineEntry) -> Void) {
    completion(loadLatestEntry())
  }

  public func getTimeline(in context: Context, completion: @escaping (Timeline<RunCyraTimelineEntry>) -> Void) {
    let entry = loadLatestEntry()
    // Refresh every 30 minutes or when app exports new payload
    let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
    let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
    completion(timeline)
  }

  private func loadLatestEntry() -> RunCyraTimelineEntry {
    let defaults = UserDefaults(suiteName: appGroupId) ?? UserDefaults.standard
    guard let payload = defaults.dictionary(forKey: payloadKey) else {
      return RunCyraTimelineEntry(date: Date())
    }

    let athlete = payload["athleteName"] as? String ?? "Běžec"
    let surfaces = payload["surfaces"] as? [[String: Any]] ?? []

    var primaryMetric = "— km"
    var secondaryMetric = "Čeká na data"
    var summary = "Otevři RUNCYRA pro synchronizaci"
    var priorityLabel = "ČEKÁ NA DATA"

    if let first = surfaces.first {
      primaryMetric = first["primaryMetric"] as? String ?? primaryMetric
      secondaryMetric = first["secondaryMetric"] as? String ?? secondaryMetric
      summary = first["summary"] as? String ?? summary
      priorityLabel = first["priorityLabel"] as? String ?? priorityLabel
    }

    let rawRecovery = payload["recoveryScore"] as? Int
    let recoveryScore = (rawRecovery != nil && (0...100).contains(rawRecovery!)) ? rawRecovery : nil

    var parsedVolumes: [Double] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
    if let rawVolumes = payload["weeklyVolumes"] as? [Double], !rawVolumes.isEmpty {
      for idx in 0..<min(7, rawVolumes.count) {
        parsedVolumes[idx] = max(0.0, rawVolumes[idx])
      }
    } else if let rawNumbers = payload["weeklyVolumes"] as? [NSNumber], !rawNumbers.isEmpty {
      for idx in 0..<min(7, rawNumbers.count) {
        parsedVolumes[idx] = max(0.0, rawNumbers[idx].doubleValue)
      }
    }

    return RunCyraTimelineEntry(
      date: Date(),
      athleteName: athlete,
      primaryMetric: primaryMetric,
      secondaryMetric: secondaryMetric,
      summary: summary,
      priorityLabel: priorityLabel,
      recoveryScore: recoveryScore,
      weeklyVolumes: parsedVolumes,
      hasLiveData: !surfaces.isEmpty || recoveryScore != nil,
      isPlaceholder: false
    )
  }
}

// MARK: - Small Bento Widget View (systemSmall)

struct RunCyraWidgetSmallView: View {
  let entry: RunCyraTimelineEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      // Header: Monogram + Status Pill
      HStack {
        ZStack {
          Circle()
            .fill(Color(red: 56/255, green: 189/255, blue: 248/255).opacity(0.18))
            .frame(width: 24, height: 24)
          Image(systemName: "figure.run")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
        }

        Spacer()

        if let recoveryScore = entry.recoveryScore {
          Text("\(recoveryScore)%")
            .font(.system(size: 10, weight: .heavy))
            .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
              Capsule().fill(Color(red: 48/255, green: 209/255, blue: 88/255).opacity(0.16))
            )
        } else {
          Text("BEZ DAT")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(Color(white: 0.65))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
              Capsule().fill(Color(white: 0.16))
            )
        }
      }

      Spacer()

      // Primary Metric
      VStack(alignment: .leading, spacing: 1) {
        Text("TÝDEN")
          .font(.system(size: 9, weight: .bold))
          .foregroundStyle(Color(white: 0.55))

        Text(entry.primaryMetric)
          .font(.system(size: 24, weight: .bold, design: .rounded))
          .monospacedDigit()
          .foregroundStyle(.white)

        Text(entry.secondaryMetric)
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
          .lineLimit(1)
      }

      // Bottom Recovery Indicator
      GeometryReader { geo in
        let clampedScore = CGFloat(max(0, min(100, entry.recoveryScore ?? 0)))
        ZStack(alignment: .leading) {
          Capsule()
            .fill(Color(white: 0.16))
            .frame(height: 4)
          Capsule()
            .fill(
              LinearGradient(
                colors: [Color(red: 56/255, green: 189/255, blue: 248/255), Color(red: 48/255, green: 209/255, blue: 88/255)],
                startPoint: .leading,
                endPoint: .trailing
              )
            )
            .frame(width: geo.size.width * clampedScore / 100.0, height: 4)
        }
      }
      .frame(height: 4)
    }
    .padding(14)
    .runCyraWidgetBackground(Color(red: 20/255, green: 20/255, blue: 22/255))
  }
}

// MARK: - Medium Bento HUD View (systemMedium)

struct RunCyraWidgetMediumView: View {
  let entry: RunCyraTimelineEntry

  private let daysOfWeek = ["Po", "Út", "St", "Čt", "Pá", "So", "Ne"]

  var body: some View {
    HStack(spacing: 14) {
      // Left Column: Weekly Volume + 7-Day Chart
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 5) {
          Image(systemName: "figure.run")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
          Text("TÝDENNÍ OBJEM")
            .font(.system(size: 10, weight: .heavy))
            .foregroundStyle(Color(white: 0.6))
        }

        HStack(alignment: .firstTextBaseline, spacing: 3) {
          Text(entry.primaryMetric.replacingOccurrences(of: " km", with: ""))
            .font(.system(size: 26, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white)
          Text("km")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color(white: 0.6))
        }

        Spacer()

        // 7-day Apple Fitness Column Bars
        HStack(alignment: .bottom, spacing: 5) {
          ForEach(0..<entry.weeklyVolumes.count, id: \.self) { idx in
            let vol = entry.weeklyVolumes[idx]
            let maxVol = max(1.0, entry.weeklyVolumes.max() ?? 10.0)
            let heightRatio = min(1.0, vol / maxVol)

            VStack(spacing: 2) {
              ZStack(alignment: .bottom) {
                Capsule()
                  .fill(Color(white: 0.16))
                  .frame(width: 8, height: 26)
                if vol > 0 {
                  Capsule()
                    .fill(
                      idx == 5 // sobotní long run
                        ? Color(red: 48/255, green: 209/255, blue: 88/255)
                        : Color(red: 56/255, green: 189/255, blue: 248/255)
                    )
                    .frame(width: 8, height: max(6, 26 * heightRatio))
                }
              }
              Text(daysOfWeek[idx])
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(Color(white: 0.5))
            }
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      Divider()
        .background(Color(white: 0.15))

      // Right Column: Recovery, Summary, Quick Action
      VStack(alignment: .leading, spacing: 8) {
        // Recovery Badge
        HStack(spacing: 4) {
          if let recoveryScore = entry.recoveryScore {
            Circle()
              .fill(Color(red: 48/255, green: 209/255, blue: 88/255))
              .frame(width: 6, height: 6)
            Text("\(recoveryScore)% REGENERACE")
              .font(.system(size: 10, weight: .heavy))
              .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
          } else {
            Circle()
              .fill(Color(white: 0.5))
              .frame(width: 6, height: 6)
            Text("BEZ DAT")
              .font(.system(size: 10, weight: .heavy))
              .foregroundStyle(Color(white: 0.65))
          }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
          Capsule().fill(
            entry.recoveryScore != nil
              ? Color(red: 48/255, green: 209/255, blue: 88/255).opacity(0.14)
              : Color(white: 0.16)
          )
        )

        Text(entry.priorityLabel)
          .font(.system(size: 12, weight: .bold))
          .foregroundStyle(.white)
          .lineLimit(1)

        Text(entry.summary)
          .font(.system(size: 10, weight: .medium))
          .foregroundStyle(Color(white: 0.65))
          .lineLimit(2)

        Spacer()

        // 1-Tap Quick Run Interactive Button (iOS 17+) / Deep-Link Fallback (iOS 15.5-16)
        #if canImport(AppIntents)
        if #available(iOS 17.0, *) {
          Button(intent: StartRunCyraActivityIntent()) {
            quickRunPillLabel
          }
          .buttonStyle(.plain)
        } else {
          Link(destination: URL(string: "runcyra://run/quick_start")!) {
            quickRunPillLabel
          }
        }
        #else
        Link(destination: URL(string: "runcyra://run/quick_start")!) {
          quickRunPillLabel
        }
        #endif
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(14)
    .runCyraWidgetBackground(Color(red: 20/255, green: 20/255, blue: 22/255))
  }

  private var quickRunPillLabel: some View {
    HStack(spacing: 5) {
      Image(systemName: "bolt.fill")
        .font(.system(size: 10))
      Text("VYBĚHNOUT")
        .font(.system(size: 10, weight: .heavy))
    }
    .foregroundStyle(.black)
    .frame(maxWidth: .infinity)
    .padding(.vertical, 6)
    .background(
      Capsule().fill(Color(red: 56/255, green: 189/255, blue: 248/255))
    )
  }
}

// MARK: - Accessory Widgets (Lock Screen & Apple Watch)

@available(iOS 16.0, *)
struct RunCyraWidgetAccessoryView: View {
  @Environment(\.widgetFamily) var family
  let entry: RunCyraTimelineEntry

  var body: some View {
    Group {
      switch family {
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 3) {
            Image(systemName: "figure.run")
              .font(.system(size: 10))
            Text("RUNCYRA")
              .font(.system(size: 10, weight: .bold))
          }
          Text(entry.primaryMetric)
            .font(.system(size: 16, weight: .bold))
          Text(entry.secondaryMetric)
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
        }
      case .accessoryCircular:
        ZStack {
          AccessoryWidgetBackground()
          VStack(spacing: 0) {
            Image(systemName: "figure.run")
              .font(.system(size: 12, weight: .bold))
            Text(entry.primaryMetric.replacingOccurrences(of: " km", with: "k"))
              .font(.system(size: 10, weight: .heavy))
          }
        }
      case .accessoryInline:
        HStack(spacing: 2) {
          Image(systemName: "figure.run")
          Text("\(entry.primaryMetric) • \(entry.secondaryMetric)")
        }
      default:
        Text(entry.primaryMetric)
      }
    }
    .runCyraWidgetBackground(Color.clear)
  }
}

// MARK: - Main Home Screen Widget

public struct RunCyraHomeScreenWidget: Widget {
  public let kind: String = "RunCyraHomeScreenWidget"

  public init() {}

  private var supportedWidgetFamilies: [WidgetFamily] {
    if #available(iOS 16.0, *) {
      return [
        .systemSmall,
        .systemMedium,
        .accessoryRectangular,
        .accessoryCircular,
        .accessoryInline,
      ]
    } else {
      return [
        .systemSmall,
        .systemMedium,
      ]
    }
  }

  public var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: RunCyraTimelineProvider()) { entry in
      RunCyraWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("RunCyra Trénink")
    .description("Sledujte týdenní kilometráž, regeneraci a rychle vystartujte do běhu přímo z plochy.")
    .supportedFamilies(supportedWidgetFamilies)
    .runCyraContentMarginsDisabledIfAvailable()
  }
}

// MARK: - Entry View Router

struct RunCyraWidgetEntryView: View {
  @Environment(\.widgetFamily) var family
  let entry: RunCyraTimelineEntry

  var body: some View {
    if #available(iOS 16.0, *) {
      switch family {
      case .systemSmall:
        RunCyraWidgetSmallView(entry: entry)
      case .systemMedium:
        RunCyraWidgetMediumView(entry: entry)
      case .accessoryRectangular, .accessoryCircular, .accessoryInline:
        RunCyraWidgetAccessoryView(entry: entry)
      default:
        RunCyraWidgetSmallView(entry: entry)
      }
    } else {
      switch family {
      case .systemMedium:
        RunCyraWidgetMediumView(entry: entry)
      default:
        RunCyraWidgetSmallView(entry: entry)
      }
    }
  }
}

// MARK: - Consolidated RunCyra Widget Bundle

@main
public struct RunCyraWidgetBundle: WidgetBundle {
  public init() {}

  @WidgetBundleBuilder
  public var body: some Widget {
    RunCyraHomeScreenWidget()
    #if canImport(ActivityKit)
    if #available(iOS 16.1, *) {
      RunCyraLiveActivityWidget()
      RunCyraGymRestLiveActivityWidget()
    }
    #endif
    #if canImport(AppIntents)
    if #available(iOS 18.0, *) {
      RunCyraQuickRunControlWidget()
    }
    #endif
  }
}

#endif
