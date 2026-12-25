import Foundation
import HealthKit
import WatchConnectivity
import WatchKit
#if canImport(WidgetKit)
import WidgetKit
#endif

final class WatchSessionController: NSObject, ObservableObject {
  @Published var liveActive = false
  @Published var distanceKm: Double = 0.0
  @Published var pace = "--:--"
  @Published var formattedDuration = "00:00"
  @Published var heartRate = 0
  @Published var heartRateZone = 1
  @Published var isPaused = false
  @Published var activityType = NSLocalizedString("watch.default.activity", comment: "")

  @Published var recoveryScore: Int?
  @Published var weeklyDistanceKm: Double = 0.0
  @Published var priorityLabel = NSLocalizedString("watch.default.priority", comment: "")
  @Published var summary = NSLocalizedString("watch.default.summary", comment: "")
  @Published var scheduledWorkoutTitle: String?
  @Published var scheduledWorkoutSummary: String?

  @Published var isStandaloneRunning = false
  @Published var standaloneElapsedSeconds = 0
  @Published var standaloneStatusMessage = ""
  @Published var lastSplitNotice = ""
  @Published var targetZoneMin: Int?
  @Published var targetZoneMax: Int?
  @Published var currentIntervalLabel: String?
  @Published var zoneDriftAlert = ""

  private let healthStore = HKHealthStore()
  private var workoutSession: HKWorkoutSession?
  private var workoutBuilder: HKLiveWorkoutBuilder?
  private var elapsedTimer: Timer?
  private var standaloneDistanceMeters: Double = 0.0
  private var lastCompletedKmSplit = 0
  private var splitBannerWorkItem: DispatchWorkItem?
  private var lastZoneAlertAt: Date?
  private var activeUserId: String?
  private var activeSessionEpoch: Int?

  private static let appGroupSuite = "group.runcyra.surfaces"
  private static let watchSnapshotDefaultsKey = "watch_readiness_snapshot_v1"

  override init() {
    super.init()
    activateConnectivity()
  }

  deinit {
    elapsedTimer?.invalidate()
    splitBannerWorkItem?.cancel()
  }

  func activateConnectivity() {
    guard WCSession.isSupported() else { return }
    let session = WCSession.default
    session.delegate = self
    session.activate()
    applyPayload(session.receivedApplicationContext)
  }

  func sendCommand(_ command: String) {
    playCommandHaptic(for: command)
    guard WCSession.isSupported() else { return }
    let payload: [String: Any] = [
      "command": command,
      "timestamp": ISO8601DateFormatter().string(from: Date()),
    ]
    let session = WCSession.default
    if session.isReachable {
      session.sendMessage(payload, replyHandler: nil) { _ in
        session.transferUserInfo(payload)
      }
    } else {
      session.transferUserInfo(payload)
    }
  }

  func startStandaloneRun() {
    guard HKHealthStore.isHealthDataAvailable() else {
      standaloneStatusMessage = NSLocalizedString("watch.error.health_unavailable", comment: "")
      return
    }

    let typesToShare: Set<HKSampleType> = [HKObjectType.workoutType()]
    let typesToRead: Set<HKObjectType> = [
      HKQuantityType(.heartRate),
      HKQuantityType(.distanceWalkingRunning),
      HKQuantityType(.activeEnergyBurned),
      HKObjectType.workoutType(),
    ]

    healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead) {
      [weak self] authorized, error in
      DispatchQueue.main.async {
        guard let self else { return }
        if !authorized {
          self.standaloneStatusMessage =
            error?.localizedDescription ?? NSLocalizedString("watch.error.health_denied", comment: "")
          return
        }
        self.beginWorkoutSession()
      }
    }
  }

  func togglePauseStandaloneRun() {
    guard let workoutSession else { return }
    if workoutSession.state == .running {
      workoutSession.pause()
      isPaused = true
      WKInterfaceDevice.current().play(.stop)
    } else if workoutSession.state == .paused {
      workoutSession.resume()
      isPaused = false
      WKInterfaceDevice.current().play(.start)
    }
  }

  func endStandaloneRun() {
    elapsedTimer?.invalidate()
    elapsedTimer = nil
    WKInterfaceDevice.current().play(.success)

    let capturedDuration = standaloneElapsedSeconds
    let capturedDistance = standaloneDistanceMeters / 1000.0
    let capturedHeartRate = heartRate

    workoutSession?.end()
    guard let builder = workoutBuilder else {
      resetStandaloneState(
        distanceKm: capturedDistance,
        durationSeconds: capturedDuration,
        heartRate: capturedHeartRate
      )
      return
    }

    let endDate = Date()
    builder.endCollection(withEnd: endDate) { [weak self] _, _ in
      builder.finishWorkout { _, _ in
        DispatchQueue.main.async {
          self?.resetStandaloneState(
            distanceKm: capturedDistance,
            durationSeconds: capturedDuration,
            heartRate: capturedHeartRate
          )
        }
      }
    }
  }

  private func beginWorkoutSession() {
    let config = HKWorkoutConfiguration()
    config.activityType = .running
    config.locationType = .outdoor

    do {
      let session = try HKWorkoutSession(healthStore: healthStore, configuration: config)
      let builder = session.associatedWorkoutBuilder()
      builder.dataSource = HKLiveWorkoutDataSource(
        healthStore: healthStore,
        workoutConfiguration: config
      )

      session.delegate = self
      builder.delegate = self

      workoutSession = session
      workoutBuilder = builder
      standaloneElapsedSeconds = 0
      standaloneDistanceMeters = 0.0
      lastCompletedKmSplit = 0
      lastSplitNotice = ""
      distanceKm = 0.0
      heartRate = 0
      heartRateZone = 1
      pace = "--:--"
      formattedDuration = "00:00"
      isPaused = false
      isStandaloneRunning = true
      standaloneStatusMessage = ""

      let startDate = Date()
      session.startActivity(with: startDate)
      builder.beginCollection(withStart: startDate) { _, _ in }
      WKInterfaceDevice.current().play(.start)

      elapsedTimer?.invalidate()
      elapsedTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) {
        [weak self] _ in
        guard let self, self.isStandaloneRunning, !self.isPaused else { return }
        self.standaloneElapsedSeconds += 1
        self.formattedDuration = Self.formatDuration(seconds: self.standaloneElapsedSeconds)
        self.pace = Self.formatPace(
          distanceKm: self.distanceKm,
          durationSeconds: self.standaloneElapsedSeconds
        )
      }
    } catch {
      standaloneStatusMessage = String(
        format: NSLocalizedString("watch.error.start_failed", comment: ""),
        error.localizedDescription
      )
    }
  }

  private func resetStandaloneState(
    distanceKm: Double,
    durationSeconds: Int,
    heartRate: Int
  ) {
    isStandaloneRunning = false
    isPaused = false
    workoutSession = nil
    workoutBuilder = nil
    standaloneElapsedSeconds = 0
    standaloneDistanceMeters = 0.0
    lastCompletedKmSplit = 0
    lastSplitNotice = ""

    if WCSession.isSupported(), let ownerUserId = activeUserId, !ownerUserId.isEmpty {
      var userInfo: [String: Any] = [
        "command": "completed_workout",
        "userId": ownerUserId,
        "distanceKm": distanceKm,
        "durationSeconds": durationSeconds,
        "heartRate": heartRate,
        "endedAt": ISO8601DateFormatter().string(from: Date()),
      ]
      if let epoch = activeSessionEpoch {
        userInfo["sessionEpoch"] = epoch
      }
      WCSession.default.transferUserInfo(userInfo)
    }
  }

  private func playCommandHaptic(for command: String) {
    switch command {
    case "start_run", "resume":
      WKInterfaceDevice.current().play(.start)
    case "pause", "stop_run":
      WKInterfaceDevice.current().play(.stop)
    case "lap":
      WKInterfaceDevice.current().play(.click)
    default:
      break
    }
  }

  private func handleDistanceSplitMilestone(distanceKm: Double) {
    let completedKm = Int(floor(distanceKm))
    guard completedKm > lastCompletedKmSplit, completedKm > 0 else { return }
    lastCompletedKmSplit = completedKm
    WKInterfaceDevice.current().play(.notification)
    lastSplitNotice = String(
      format: NSLocalizedString("watch.split.banner", comment: ""),
      completedKm,
      pace
    )
    splitBannerWorkItem?.cancel()
    let workItem = DispatchWorkItem { [weak self] in
      self?.lastSplitNotice = ""
    }
    splitBannerWorkItem = workItem
    DispatchQueue.main.asyncAfter(deadline: .now() + 4.0, execute: workItem)
  }

  private func evaluateHeartRateZoneDrift(zone: Int) {
    guard let minZ = targetZoneMin, let maxZ = targetZoneMax, zone > 0 else {
      zoneDriftAlert = ""
      return
    }
    if zone >= minZ && zone <= maxZ {
      zoneDriftAlert = ""
      return
    }

    let now = Date()
    if let lastAlert = lastZoneAlertAt, now.timeIntervalSince(lastAlert) < 20.0 {
      return
    }
    lastZoneAlertAt = now

    if zone < minZ {
      WKInterfaceDevice.current().play(.directionUp)
      zoneDriftAlert = "Zrychli • cíl Z\(minZ)–Z\(maxZ)"
    } else {
      WKInterfaceDevice.current().play(.directionDown)
      zoneDriftAlert = "Zpomal • cíl Z\(minZ)–Z\(maxZ)"
    }
  }

  private func applyPayload(_ payload: [String: Any]) {
    guard !payload.isEmpty else { return }
    DispatchQueue.main.async {
      if payload["signedOut"] as? Bool == true {
        self.resetForSignOut()
        return
      }
      if let userId = payload["userId"] as? String, !userId.isEmpty {
        self.activeUserId = userId
      }
      if let sessionEpoch = payload["sessionEpoch"] as? Int {
        self.activeSessionEpoch = sessionEpoch
      } else if let epochNum = payload["sessionEpoch"] as? NSNumber {
        self.activeSessionEpoch = epochNum.intValue
      }
      if let liveActive = payload["liveActive"] as? Bool {
        self.liveActive = liveActive
      }
      if !self.isStandaloneRunning {
        if let distanceKm = payload["distanceKm"] as? Double {
          self.distanceKm = distanceKm
        } else if let distanceNum = payload["distanceKm"] as? NSNumber {
          self.distanceKm = distanceNum.doubleValue
        }
        if let pace = payload["pace"] as? String {
          self.pace = pace
        }
        if let duration = payload["formattedDuration"] as? String {
          self.formattedDuration = duration
        }
        if let hr = payload["heartRate"] as? Int {
          self.heartRate = hr
        }
        if let zone = payload["heartRateZone"] as? Int {
          let clamped = max(1, min(5, zone))
          self.heartRateZone = clamped
          self.evaluateHeartRateZoneDrift(zone: clamped)
        }
        if let minZ = payload["targetZoneMin"] as? Int {
          self.targetZoneMin = max(1, min(5, minZ))
        }
        if let maxZ = payload["targetZoneMax"] as? Int {
          self.targetZoneMax = max(1, min(5, maxZ))
        }
        if let intervalText = payload["currentIntervalLabel"] as? String {
          self.currentIntervalLabel = intervalText.isEmpty ? nil : intervalText
        }
        if let paused = payload["isPaused"] as? Bool {
          self.isPaused = paused
        }
        if let activityType = payload["activityType"] as? String {
          self.activityType = activityType
        }
        if self.liveActive {
          self.handleDistanceSplitMilestone(distanceKm: self.distanceKm)
        } else {
          self.lastCompletedKmSplit = 0
          self.lastSplitNotice = ""
        }
      }

      if let recovery = payload["recoveryScore"] as? Int {
        self.recoveryScore = max(0, min(100, recovery))
      }
      if let weekly = payload["weeklyDistanceKm"] as? Double {
        self.weeklyDistanceKm = weekly
      } else if let weeklyNum = payload["weeklyDistanceKm"] as? NSNumber {
        self.weeklyDistanceKm = weeklyNum.doubleValue
      }
      if let priority = payload["priorityLabel"] as? String, !priority.isEmpty {
        self.priorityLabel = priority
      }
      if let summaryText = payload["summary"] as? String, !summaryText.isEmpty {
        self.summary = summaryText
      }
      if let workoutPayload = (payload["scheduledWorkout"] as? [String: Any])
        ?? ((payload["command"] as? String == "scheduled_workout") ? (payload["payload"] as? [String: Any]) : nil) {
        let title = (workoutPayload["name"] as? String) ?? (workoutPayload["title"] as? String)
        let desc = (workoutPayload["description"] as? String) ?? (workoutPayload["compactSummary"] as? String)
        if let title, !title.isEmpty {
          self.scheduledWorkoutTitle = title
          self.priorityLabel = title
        }
        if let desc, !desc.isEmpty {
          self.scheduledWorkoutSummary = desc
          self.summary = desc
        }
      }
      self.persistSharedWatchSnapshot()
    }
  }

  private func resetForSignOut() {
    activeUserId = nil
    activeSessionEpoch = nil
    liveActive = false
    isPaused = false

    // Cancel any queued standalone workouts so they cannot leak into the next account.
    if WCSession.isSupported() {
      for transfer in WCSession.default.outstandingUserInfoTransfers {
        if (transfer.userInfo["command"] as? String) == "completed_workout" {
          transfer.cancel()
        }
      }
    }

    // Unconditionally end and discard any in-progress standalone workout on sign-out.
    elapsedTimer?.invalidate()
    elapsedTimer = nil
    workoutSession?.end()
    workoutBuilder?.discardWorkout()
    workoutSession = nil
    workoutBuilder = nil
    isStandaloneRunning = false
    standaloneElapsedSeconds = 0
    standaloneDistanceMeters = 0.0
    distanceKm = 0.0
    pace = "--:--"
    formattedDuration = "00:00"
    heartRate = 0
    heartRateZone = 1
    lastCompletedKmSplit = 0
    lastSplitNotice = ""
    recoveryScore = nil
    weeklyDistanceKm = 0.0
    priorityLabel = NSLocalizedString("watch.default.priority", comment: "")
    summary = NSLocalizedString("watch.default.summary", comment: "")
    scheduledWorkoutTitle = nil
    scheduledWorkoutSummary = nil
    targetZoneMin = nil
    targetZoneMax = nil
    currentIntervalLabel = nil
    zoneDriftAlert = ""

    if let defaults = UserDefaults(suiteName: Self.appGroupSuite) {
      defaults.removeObject(forKey: Self.watchSnapshotDefaultsKey)
    }
    #if canImport(WidgetKit)
    WidgetCenter.shared.reloadAllTimelines()
    #endif
  }

  private func persistSharedWatchSnapshot() {
    guard let defaults = UserDefaults(suiteName: Self.appGroupSuite) else { return }
    let snapshot: [String: Any] = [
      "recoveryScore": recoveryScore ?? -1,
      "weeklyDistanceKm": weeklyDistanceKm,
      "priorityLabel": priorityLabel,
      "summary": summary,
      "updatedAt": ISO8601DateFormatter().string(from: Date()),
    ]
    defaults.set(snapshot, forKey: Self.watchSnapshotDefaultsKey)
    #if canImport(WidgetKit)
    WidgetCenter.shared.reloadAllTimelines()
    #endif
  }

  private static func formatDuration(seconds: Int) -> String {
    let h = seconds / 3600
    let m = (seconds % 3600) / 60
    let s = seconds % 60
    if h > 0 {
      return String(format: "%d:%02d:%02d", h, m, s)
    }
    return String(format: "%02d:%02d", m, s)
  }

  private static func formatPace(distanceKm: Double, durationSeconds: Int) -> String {
    guard distanceKm > 0.02, durationSeconds > 0 else { return "--:--" }
    let secPerKm = Int((Double(durationSeconds) / distanceKm).rounded())
    guard secPerKm > 0, secPerKm < 3600 else { return "--:--" }
    return String(format: "%d:%02d", secPerKm / 60, secPerKm % 60)
  }

  private static func estimateZone(bpm: Int) -> Int {
    if bpm <= 125 { return 1 }
    if bpm <= 145 { return 2 }
    if bpm <= 162 { return 3 }
    if bpm <= 176 { return 4 }
    return 5
  }
}

extension WatchSessionController: WCSessionDelegate {
  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    applyPayload(session.receivedApplicationContext)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    applyPayload(message)
  }

  func session(
    _ session: WCSession,
    didReceiveApplicationContext applicationContext: [String: Any]
  ) {
    applyPayload(applicationContext)
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    applyPayload(userInfo)
  }
}

extension WatchSessionController: HKWorkoutSessionDelegate {
  func workoutSession(
    _ workoutSession: HKWorkoutSession,
    didChangeTo toState: HKWorkoutSessionState,
    from fromState: HKWorkoutSessionState,
    date: Date
  ) {
    DispatchQueue.main.async {
      self.isPaused = (toState == .paused)
    }
  }

  func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
    DispatchQueue.main.async {
      self.standaloneStatusMessage = error.localizedDescription
    }
  }
}

extension WatchSessionController: HKLiveWorkoutBuilderDelegate {
  func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

  func workoutBuilder(
    _ workoutBuilder: HKLiveWorkoutBuilder,
    didCollectDataOf collectedTypes: Set<HKSampleType>
  ) {
    for type in collectedTypes {
      guard let quantityType = type as? HKQuantityType,
            let statistics = workoutBuilder.statistics(for: quantityType)
      else { continue }

      if quantityType == HKQuantityType(.heartRate) {
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        if let value = statistics.mostRecentQuantity()?.doubleValue(for: bpmUnit) {
          let roundedBpm = Int(value.rounded())
          DispatchQueue.main.async {
            self.heartRate = roundedBpm
            let computedZone = Self.estimateZone(bpm: roundedBpm)
            self.heartRateZone = computedZone
            self.evaluateHeartRateZoneDrift(zone: computedZone)
          }
        }
      } else if quantityType == HKQuantityType(.distanceWalkingRunning) {
        if let meters = statistics.sumQuantity()?.doubleValue(for: .meter()) {
          DispatchQueue.main.async {
            self.standaloneDistanceMeters = meters
            self.distanceKm = meters / 1000.0
            self.pace = Self.formatPace(
              distanceKm: self.distanceKm,
              durationSeconds: self.standaloneElapsedSeconds
            )
            self.handleDistanceSplitMilestone(distanceKm: self.distanceKm)
          }
        }
      }
    }
  }
}
