import SwiftUI
#if canImport(WidgetKit) && canImport(ActivityKit)
import WidgetKit
import ActivityKit

// MARK: - RunCyra Live Activity Widget Configuration

@available(iOS 16.1, *)
public struct RunCyraLiveActivityWidget: Widget {
  public init() {}

  public var body: some WidgetConfiguration {
    ActivityConfiguration(for: RunningActivityAttributes.self) { context in
      RunningLockScreenView(context: context)
        .activityBackgroundTint(Color(red: 18/255, green: 18/255, blue: 20/255))
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        // Expanded Leading
        DynamicIslandExpandedRegion(.leading) {
          VStack(alignment: .leading, spacing: 2) {
            Text("VZDÁLENOST")
              .font(.system(size: 10, weight: .semibold))
              .foregroundStyle(Color(white: 0.6))
            HStack(alignment: .firstTextBaseline, spacing: 2) {
              Text(String(format: "%.2f", context.state.distanceKm))
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
              Text("km")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color(white: 0.7))
            }
          }
          .padding(.leading, 8)
        }

        // Expanded Trailing
        DynamicIslandExpandedRegion(.trailing) {
          VStack(alignment: .trailing, spacing: 2) {
            Text("TEMPO")
              .font(.system(size: 10, weight: .semibold))
              .foregroundStyle(Color(white: 0.6))
            HStack(alignment: .firstTextBaseline, spacing: 2) {
              Text(context.state.pace)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
              Text("/km")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color(white: 0.7))
            }
          }
          .padding(.trailing, 8)
        }

        // Expanded Center
        DynamicIslandExpandedRegion(.center) {
          VStack(spacing: 2) {
            HStack(spacing: 4) {
              Image(systemName: "figure.run")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
              Text(context.attributes.activityType)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
            }
            if context.state.isPaused {
              Text(context.state.formattedDuration)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.orange)
            } else {
              Text(timerInterval: context.attributes.startTime...Date.distantFuture, countsDown: false)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            }
          }
        }

        // Expanded Bottom
        DynamicIslandExpandedRegion(.bottom) {
          HStack {
            // Heart Rate & Zone Badge
            HStack(spacing: 5) {
              Image(systemName: "heart.fill")
                .font(.system(size: 11))
                .foregroundStyle(Color(red: 255/255, green: 45/255, blue: 85/255))
              Text("\(context.state.heartRate > 0 ? "\(context.state.heartRate)" : "--") BPM")
                .font(.system(size: 12, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.white)

              // Zone Pill
              Text("Z\(context.state.heartRateZone)")
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(.black)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                  Capsule().fill(zoneColor(for: context.state.heartRateZone))
                )
            }

            Spacer()

            if context.state.isPaused {
              Text("POZASTAVENO")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                  Capsule().fill(Color.orange.opacity(0.15))
                )
            } else if let cheer = context.state.latestCheer, !cheer.isEmpty {
              HStack(spacing: 4) {
                Image(systemName: "megaphone.fill")
                  .font(.system(size: 10))
                  .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
                Text(cheer)
                  .font(.system(size: 10.5, weight: .semibold))
                  .lineLimit(1)
              }
              .foregroundStyle(.white)
            } else if let intervalLabel = context.state.currentIntervalLabel, !intervalLabel.isEmpty {
              HStack(spacing: 4) {
                Image(systemName: "bolt.fill")
                  .font(.system(size: 10))
                  .foregroundStyle(.orange)
                Text(intervalLabel)
                  .font(.system(size: 10.5, weight: .bold))
                  .lineLimit(1)
              }
              .foregroundStyle(.white)
            } else if let target = context.state.targetPace {
              HStack(spacing: 3) {
                Image(systemName: "flag.checkered")
                  .font(.system(size: 10))
                Text("Cíl: \(target)/km")
                  .font(.system(size: 11, weight: .medium))
              }
              .foregroundStyle(Color(white: 0.8))
            } else {
              HStack(spacing: 4) {
                Circle()
                  .fill(Color(red: 48/255, green: 209/255, blue: 88/255))
                  .frame(width: 6, height: 6)
                Text("RUNCYRA LIVE")
                  .font(.system(size: 10, weight: .bold))
                  .foregroundStyle(Color(white: 0.7))
              }
            }
          }
          .padding(.horizontal, 10)
          .padding(.top, 4)
        }
      } compactLeading: {
        // Compact Leading
        HStack(spacing: 3) {
          Image(systemName: "figure.run")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
          Text(String(format: "%.1f", context.state.distanceKm) + "k")
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white)
        }
      } compactTrailing: {
        // Compact Trailing
        Text(context.state.pace)
          .font(.system(size: 12, weight: .bold, design: .rounded))
          .monospacedDigit()
          .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
      } minimal: {
        // Minimal View
        Image(systemName: "figure.run")
          .font(.system(size: 11, weight: .bold))
          .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
      }
    }
  }
}

// MARK: - Lock Screen Banner Presentation

@available(iOS 16.1, *)
struct RunningLockScreenView: View {
  let context: ActivityViewContext<RunningActivityAttributes>

  var body: some View {
    VStack(spacing: 12) {
      // Header: Activity Name + Status Pill
      HStack {
        HStack(spacing: 6) {
          ZStack {
            Circle()
              .fill(Color(red: 56/255, green: 189/255, blue: 248/255).opacity(0.18))
              .frame(width: 26, height: 26)
            Image(systemName: "figure.run")
              .font(.system(size: 13, weight: .bold))
              .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
          }

          VStack(alignment: .leading, spacing: 1) {
            Text(context.attributes.activityType.uppercased())
              .font(.system(size: 12, weight: .heavy))
              .foregroundStyle(.white)
            Text(context.attributes.athleteName)
              .font(.system(size: 10, weight: .medium))
              .foregroundStyle(Color(white: 0.6))
          }
        }

        Spacer()

        if context.state.isPaused {
          HStack(spacing: 4) {
            Image(systemName: "pause.fill")
              .font(.system(size: 9))
            Text("POZASTAVENO")
              .font(.system(size: 10, weight: .heavy))
          }
          .foregroundStyle(.orange)
          .padding(.horizontal, 9)
          .padding(.vertical, 4)
          .background(
            Capsule().fill(Color.orange.opacity(0.18))
          )
        } else {
          HStack(spacing: 5) {
            Circle()
              .fill(Color(red: 48/255, green: 209/255, blue: 88/255))
              .frame(width: 6, height: 6)
            Text("LIVE")
              .font(.system(size: 10, weight: .heavy))
              .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
          }
          .padding(.horizontal, 9)
          .padding(.vertical, 4)
          .background(
            Capsule().fill(Color(red: 48/255, green: 209/255, blue: 88/255).opacity(0.16))
          )
        }
      }

      // 3-Column Bento Telemetry HUD
      HStack(spacing: 8) {
        // 1. Vzdálenost
        VStack(spacing: 3) {
          Text("VZDÁLENOST")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(Color(white: 0.55))
          HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(String(format: "%.2f", context.state.distanceKm))
              .font(.system(size: 26, weight: .bold, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(.white)
            Text("km")
              .font(.system(size: 11, weight: .medium))
              .foregroundStyle(Color(white: 0.6))
          }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(white: 0.12))
        )

        // 2. Tempo
        VStack(spacing: 3) {
          Text("TEMPO")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(Color(white: 0.55))
          HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(context.state.pace)
              .font(.system(size: 26, weight: .bold, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
            Text("/km")
              .font(.system(size: 11, weight: .medium))
              .foregroundStyle(Color(white: 0.6))
          }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(white: 0.12))
        )

        // 3. Čas
        VStack(spacing: 3) {
          Text("ČAS")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(Color(white: 0.55))
          if context.state.isPaused {
            Text(context.state.formattedDuration)
              .font(.system(size: 24, weight: .bold, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(.orange)
          } else {
            Text(timerInterval: context.attributes.startTime...Date.distantFuture, countsDown: false)
              .font(.system(size: 24, weight: .bold, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(.white)
          }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(white: 0.12))
        )
      }

      // Bottom Row: HR & Zone Pill + Target / Branding
      HStack {
        HStack(spacing: 6) {
          Image(systemName: "heart.fill")
            .font(.system(size: 12))
            .foregroundStyle(Color(red: 255/255, green: 45/255, blue: 85/255))
          Text(context.state.heartRate > 0 ? "\(context.state.heartRate) BPM" : "-- BPM")
            .font(.system(size: 13, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.white)

          Text("Z\(context.state.heartRateZone) \(zoneLabel(for: context.state.heartRateZone))")
            .font(.system(size: 10, weight: .heavy))
            .foregroundStyle(.black)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
              Capsule().fill(zoneColor(for: context.state.heartRateZone))
            )
        }

        Spacer()

        if let cheer = context.state.latestCheer, !cheer.isEmpty {
          HStack(spacing: 4) {
            Image(systemName: "megaphone.fill")
              .font(.system(size: 11))
              .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
            Text(cheer)
              .font(.system(size: 11.5, weight: .semibold))
              .lineLimit(1)
              .foregroundStyle(.white)
          }
        } else if let intervalLabel = context.state.currentIntervalLabel, !intervalLabel.isEmpty {
          HStack(spacing: 4) {
            Image(systemName: "bolt.fill")
              .font(.system(size: 11))
              .foregroundStyle(.orange)
            Text(intervalLabel)
              .font(.system(size: 11.5, weight: .bold))
              .lineLimit(1)
              .foregroundStyle(.white)
          }
        } else if let target = context.state.targetPace {
          HStack(spacing: 4) {
            Image(systemName: "target")
              .font(.system(size: 11))
              .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
            Text("Cíl: \(target)/km")
              .font(.system(size: 12, weight: .semibold))
              .monospacedDigit()
              .foregroundStyle(Color(white: 0.8))
          }
        } else {
          Text("RUNCYRA ENGINE")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(Color(white: 0.4))
        }
      }
    }
    .padding(14)
    .background(
      RoundedRectangle(cornerRadius: 20, style: .continuous)
        .fill(Color(red: 18/255, green: 18/255, blue: 20/255))
    )
  }
}

// MARK: - Zone Helpers

private func zoneColor(for zone: Int) -> Color {
  switch zone {
  case 1:
    return Color(red: 142/255, green: 142/255, blue: 147/255) // Apple Gray
  case 2:
    return Color(red: 48/255, green: 209/255, blue: 88/255)   // Apple Green
  case 3:
    return Color(red: 56/255, green: 189/255, blue: 248/255)  // Apple Sky Cyan
  case 4:
    return Color(red: 255/255, green: 159/255, blue: 10/255)  // Apple Orange
  case 5:
    return Color(red: 255/255, green: 69/255, blue: 58/255)   // Apple Red
  default:
    return Color.gray
  }
}

private func zoneLabel(for zone: Int) -> String {
  switch zone {
  case 1: return "REGEN"
  case 2: return "AEROBNÍ"
  case 3: return "TEMPO"
  case 4: return "PRÁH"
  case 5: return "MAX"
  default: return "ZÓNA"
  }
}

// MARK: - Gym Rest Timer Live Activity & Dynamic Island

@available(iOS 16.1, *)
public struct RunCyraGymRestLiveActivityWidget: Widget {
  public init() {}

  public var body: some WidgetConfiguration {
    ActivityConfiguration(for: GymRestTimerAttributes.self) { context in
      HStack(spacing: 12) {
        Image(systemName: "dumbbell.fill")
          .font(.system(size: 18, weight: .bold))
          .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
        VStack(alignment: .leading, spacing: 2) {
          Text(context.attributes.exerciseName)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
            .lineLimit(1)
          Text(context.state.isCompleted ? "Další série!" : "Pauza mezi sériemi")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Color(white: 0.7))
        }
        Spacer()
        if context.state.isCompleted {
          Text("JEDEME")
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
        } else {
          Text(timerInterval: Date()...context.attributes.endTime, countsDown: true)
            .font(.system(size: 24, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
        }
      }
      .padding(14)
      .activityBackgroundTint(Color(red: 18/255, green: 18/255, blue: 20/255))
      .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label(context.attributes.exerciseName, systemImage: "dumbbell.fill")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
            .lineLimit(1)
        }
        DynamicIslandExpandedRegion(.trailing) {
          if context.state.isCompleted {
            Text("GO")
              .font(.system(size: 18, weight: .heavy, design: .rounded))
              .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
          } else {
            Text(timerInterval: Date()...context.attributes.endTime, countsDown: true)
              .font(.system(size: 20, weight: .heavy, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(.white)
          }
        }
        DynamicIslandExpandedRegion(.bottom) {
          Text(context.state.isCompleted ? "Pauza skončila — další série!" : "Odpočinek běží")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Color(white: 0.75))
        }
      } compactLeading: {
        Image(systemName: "dumbbell.fill")
          .font(.system(size: 11, weight: .bold))
          .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
      } compactTrailing: {
        if context.state.isCompleted {
          Text("GO")
            .font(.system(size: 11, weight: .heavy))
            .foregroundStyle(Color(red: 48/255, green: 209/255, blue: 88/255))
        } else {
          Text(timerInterval: Date()...context.attributes.endTime, countsDown: true)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white)
        }
      } minimal: {
        Image(systemName: "timer")
          .foregroundStyle(Color(red: 56/255, green: 189/255, blue: 248/255))
      }
    }
  }
}
#endif
