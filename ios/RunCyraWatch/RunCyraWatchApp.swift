import SwiftUI

@main
struct RunCyraWatchApp: App {
  @StateObject private var controller = WatchSessionController()

  var body: some Scene {
    WindowGroup {
      TabView {
        WatchLiveRunView(controller: controller)
        WatchReadinessView(controller: controller)
      }
    }
  }
}

private struct WatchLiveRunView: View {
  @ObservedObject var controller: WatchSessionController

  private let accentCyan = Color(red: 56/255, green: 189/255, blue: 248/255)
  private let accentGreen = Color(red: 48/255, green: 209/255, blue: 88/255)

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 6) {
          Image(systemName: "figure.run")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(accentCyan)
          Text(
            controller.isStandaloneRunning
              ? NSLocalizedString("watch.title.standalone", comment: "")
              : (controller.liveActive
                  ? controller.activityType.uppercased()
                  : NSLocalizedString("watch.title.live", comment: ""))
          )
          .font(.system(size: 11, weight: .heavy))
          .foregroundStyle(.white)
          Spacer()
          if controller.liveActive || controller.isStandaloneRunning {
            Text(
              controller.isPaused
                ? NSLocalizedString("watch.badge.paused", comment: "")
                : NSLocalizedString("watch.badge.live", comment: "")
            )
            .font(.system(size: 9, weight: .heavy))
            .foregroundStyle(controller.isPaused ? .orange : accentGreen)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
              Capsule().fill((controller.isPaused ? Color.orange : accentGreen).opacity(0.18))
            )
          }
        }

        if !controller.lastSplitNotice.isEmpty {
          Text(controller.lastSplitNotice)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.black)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(accentGreen))
        }

        if let interval = controller.currentIntervalLabel, !interval.isEmpty {
          HStack(spacing: 4) {
            Image(systemName: "bolt.fill")
              .font(.system(size: 9, weight: .bold))
            Text(interval)
              .font(.system(size: 10, weight: .bold))
              .lineLimit(1)
          }
          .foregroundStyle(.black)
          .padding(.horizontal, 8)
          .padding(.vertical, 3)
          .background(Capsule().fill(accentCyan))
        }

        if !controller.zoneDriftAlert.isEmpty {
          HStack(spacing: 4) {
            Image(systemName: "heart.circle.fill")
              .font(.system(size: 10, weight: .bold))
            Text(controller.zoneDriftAlert)
              .font(.system(size: 10, weight: .heavy))
              .lineLimit(1)
          }
          .foregroundStyle(.black)
          .padding(.horizontal, 8)
          .padding(.vertical, 3)
          .background(Capsule().fill(Color.orange))
        }

        if controller.liveActive || controller.isStandaloneRunning {
          HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(String(format: "%.2f", controller.distanceKm))
              .font(.system(size: 32, weight: .bold, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(.white)
            Text("km")
              .font(.system(size: 12, weight: .semibold))
              .foregroundStyle(Color(white: 0.65))
          }

          HStack {
            VStack(alignment: .leading, spacing: 1) {
              Text(LocalizedStringKey("watch.metric.pace"))
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color(white: 0.55))
              Text("\(controller.pace)/km")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accentGreen)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
              Text(LocalizedStringKey("watch.metric.time"))
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color(white: 0.55))
              Text(controller.formattedDuration)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
            }
          }

          HStack(spacing: 6) {
            Image(systemName: "heart.fill")
              .font(.system(size: 11))
              .foregroundStyle(Color(red: 255/255, green: 45/255, blue: 85/255))
            Text(controller.heartRate > 0 ? "\(controller.heartRate) BPM" : "-- BPM")
              .font(.system(size: 13, weight: .bold))
              .monospacedDigit()
              .foregroundStyle(.white)
            Spacer()
            Text("Z\(controller.heartRateZone)")
              .font(.system(size: 10, weight: .heavy))
              .foregroundStyle(.black)
              .padding(.horizontal, 7)
              .padding(.vertical, 2)
              .background(Capsule().fill(zoneColor(controller.heartRateZone)))
          }

          if controller.isStandaloneRunning {
            HStack(spacing: 6) {
              Button(
                controller.isPaused
                  ? NSLocalizedString("watch.button.resume", comment: "")
                  : NSLocalizedString("watch.button.pause", comment: "")
              ) {
                controller.togglePauseStandaloneRun()
              }
              .tint(controller.isPaused ? accentGreen : .orange)
              Button(LocalizedStringKey("watch.button.finish")) {
                controller.endStandaloneRun()
              }
              .tint(.red)
            }
          } else {
            HStack(spacing: 6) {
              Button(
                controller.isPaused
                  ? NSLocalizedString("watch.button.resume", comment: "")
                  : NSLocalizedString("watch.button.pause", comment: "")
              ) {
                controller.sendCommand(controller.isPaused ? "resume" : "pause")
              }
              .tint(controller.isPaused ? accentGreen : .orange)
              Button(LocalizedStringKey("watch.button.lap")) {
                controller.sendCommand("lap")
              }
              .tint(accentCyan)
            }
            Button(LocalizedStringKey("watch.button.stop_iphone")) {
              controller.sendCommand("stop_run")
            }
            .tint(.red)
          }
        } else {
          VStack(alignment: .leading, spacing: 8) {
            Text(LocalizedStringKey("watch.ready.title"))
              .font(.system(size: 16, weight: .bold))
              .foregroundStyle(.white)
            Text(LocalizedStringKey("watch.ready.subtitle"))
              .font(.system(size: 11))
              .foregroundStyle(Color(white: 0.7))

            Button {
              controller.startStandaloneRun()
            } label: {
              Label(LocalizedStringKey("watch.button.start_watch"), systemImage: "figure.run")
                .font(.system(size: 13, weight: .bold))
            }
            .tint(accentCyan)

            Button {
              controller.sendCommand("start_run")
            } label: {
              Label(LocalizedStringKey("watch.button.start_iphone"), systemImage: "iphone")
                .font(.system(size: 12, weight: .semibold))
            }
            .tint(accentGreen)

            if !controller.standaloneStatusMessage.isEmpty {
              Text(controller.standaloneStatusMessage)
                .font(.system(size: 10))
                .foregroundStyle(.orange)
            }
          }
        }
      }
      .padding(.horizontal, 6)
      .padding(.vertical, 4)
    }
    .background(Color(red: 12/255, green: 14/255, blue: 18/255))
  }

  private func zoneColor(_ zone: Int) -> Color {
    switch zone {
    case 1: return Color(red: 142/255, green: 142/255, blue: 147/255)
    case 2: return accentGreen
    case 3: return accentCyan
    case 4: return Color(red: 255/255, green: 159/255, blue: 10/255)
    case 5: return Color(red: 255/255, green: 69/255, blue: 58/255)
    default: return .gray
    }
  }
}

private struct WatchReadinessView: View {
  @ObservedObject var controller: WatchSessionController

  private let accentCyan = Color(red: 56/255, green: 189/255, blue: 248/255)
  private let accentGreen = Color(red: 48/255, green: 209/255, blue: 88/255)

  var body: some View {
    ScrollView {
      VStack(spacing: 10) {
        ZStack {
          let progress = CGFloat(max(0, min(100, controller.recoveryScore ?? 0))) / 100.0
          Circle()
            .stroke(Color(white: 0.18), lineWidth: 8)
          Circle()
            .trim(from: 0, to: progress)
            .stroke(
              LinearGradient(
                colors: [accentCyan, accentGreen],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
              ),
              style: StrokeStyle(lineWidth: 8, lineCap: .round)
            )
            .rotationEffect(.degrees(-90))
          VStack(spacing: 1) {
            Text(controller.recoveryScore.map { "\($0)%" } ?? "—")
              .font(.system(size: 22, weight: .bold, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(.white)
            Text(LocalizedStringKey("watch.metric.recovery"))
              .font(.system(size: 8, weight: .heavy))
              .foregroundStyle(Color(white: 0.6))
          }
        }
        .frame(width: 96, height: 96)
        .padding(.top, 4)

        HStack {
          Text(LocalizedStringKey("watch.metric.week"))
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(Color(white: 0.55))
          Spacer()
          Text(String(format: "%.1f km", controller.weeklyDistanceKm))
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(accentCyan)
        }

        VStack(alignment: .leading, spacing: 3) {
          Text(controller.priorityLabel)
            .font(.system(size: 11, weight: .heavy))
            .foregroundStyle(.white)
          Text(controller.summary)
            .font(.system(size: 10))
            .foregroundStyle(Color(white: 0.7))
            .lineLimit(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.horizontal, 8)
      .padding(.vertical, 6)
    }
    .background(Color(red: 12/255, green: 14/255, blue: 18/255))
  }
}
