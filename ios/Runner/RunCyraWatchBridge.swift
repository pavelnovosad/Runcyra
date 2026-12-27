import Flutter
import Foundation
#if canImport(CoreBluetooth)
import CoreBluetooth
#endif
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif
#if canImport(ActivityKit)
import ActivityKit
#endif
#if canImport(HealthKit)
import HealthKit
#endif
#if canImport(WorkoutKit)
import WorkoutKit
#endif

/// Bridges workout telemetry and daily readiness snapshots between iPhone
/// (Flutter) and the companion Apple Watch app via `WCSession`.
final class RunCyraWatchBridge: NSObject {
  static let shared = RunCyraWatchBridge()

  private var channel: FlutterMethodChannel?
  private let contextLock = NSLock()
  private var mergedContext: [String: Any] = [:]
  private var pendingSignOutReset = false

  private override init() {
    super.init()
  }

  func start() {
    #if canImport(WatchConnectivity)
    guard WCSession.isSupported() else { return }
    let session = WCSession.default
    if session.delegate == nil {
      session.delegate = self
    }
    if session.activationState != .activated {
      session.activate()
    }
    #endif
  }

  func setup(channel: FlutterMethodChannel) {
    self.channel = channel
    start()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(
          FlutterError(
            code: "unavailable",
            message: "Watch bridge is unavailable.",
            details: nil
          )
        )
        return
      }
      self.handle(call: call, result: result)
    }
  }

  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getStatus":
      result(currentStatus())

    case "syncReadinessSnapshot":
      guard let args = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      result(updateMergedContext(with: args, sendRealtimeIfReachable: false))

    case "sendLiveWorkoutTelemetry":
      guard var args = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      args["liveActive"] = true
      args["updatedAt"] = ISO8601DateFormatter().string(from: Date())
      result(updateMergedContext(with: args, sendRealtimeIfReachable: true))

    case "clearLiveWorkoutTelemetry":
      let payload: [String: Any] = [
        "liveActive": false,
        "isPaused": false,
        "updatedAt": ISO8601DateFormatter().string(from: Date()),
      ]
      result(updateMergedContext(with: payload, sendRealtimeIfReachable: true))

    case "clearUserContextOnSignOut":
      result(clearUserContextOnSignOut())

    case "pushStructuredWorkout":
      guard let args = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      result(pushStructuredWorkoutToWatch(args))

    case "syncGymRestTimer":
      guard let args = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      result(handleGymRestTimerActivity(args))

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func pushStructuredWorkoutToWatch(_ workoutPayload: [String: Any]) -> Bool {
    let timestamp = ISO8601DateFormatter().string(from: Date())
    let contextPayload: [String: Any] = [
      "scheduledWorkout": workoutPayload,
      "scheduledWorkoutUpdatedAt": timestamp,
    ]
    let updated = updateMergedContext(with: contextPayload, sendRealtimeIfReachable: true)

    #if canImport(WatchConnectivity)
    if WCSession.isSupported() {
      let session = WCSession.default
      if session.activationState == .activated {
        session.transferUserInfo([
          "command": "scheduled_workout",
          "payload": workoutPayload,
          "updatedAt": timestamp,
        ])
      }
    }
    #endif

    #if canImport(HealthKit) && canImport(WorkoutKit)
    if #available(iOS 17.0, *) {
      let payloadCopy = workoutPayload
      Task {
        await self.scheduleWorkoutKitPlan(from: payloadCopy)
      }
    }
    #endif

    return updated
  }

  /// Converts pace bounds (seconds/km) to monotonic speed bounds (m/s) for WorkoutKit alerts.
  static func speedRangeMetersPerSecond(
    minSecondsPerKm: Double,
    maxSecondsPerKm: Double
  ) -> ClosedRange<Double>? {
    guard minSecondsPerKm.isFinite, maxSecondsPerKm.isFinite,
      minSecondsPerKm > 0, maxSecondsPerKm >= minSecondsPerKm
    else {
      return nil
    }
    return (1000.0 / maxSecondsPerKm)...(1000.0 / minSecondsPerKm)
  }

  /// Summarizes a structured workout payload deterministically for validation and unit testing.
  static func parseWorkoutBlockSummary(
    _ workoutPayload: [String: Any]
  ) -> (
    displayName: String,
    activityRaw: String,
    locationRaw: String,
    warmupCount: Int,
    intervalBlockCount: Int,
    cooldownCount: Int
  ) {
    let rawName = (workoutPayload["displayName"] as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let resolvedName = (rawName?.isEmpty == false) ? rawName! : "Runcyra Workout"
    let activityRaw = (workoutPayload["activityType"] as? String)?.lowercased() ?? "running"
    let locationRaw = (workoutPayload["location"] as? String)?.lowercased() ?? "outdoor"

    let rawBlocks = workoutPayload["blocks"] as? [[String: Any]] ?? []
    var warmupCount = 0
    var cooldownCount = 0
    var intervalBlockCount = 0
    for rawBlock in rawBlocks {
      let purpose = (rawBlock["purpose"] as? String)?.lowercased() ?? "work"
      let iterations = max(
        1,
        (rawBlock["iterations"] as? Int)
          ?? (rawBlock["iterations"] as? Double).map(Int.init)
          ?? 1
      )
      if purpose == "warmup" && warmupCount == 0 && iterations == 1 {
        warmupCount = 1
      } else if purpose == "cooldown" && cooldownCount == 0 && iterations == 1 {
        cooldownCount = 1
      } else {
        intervalBlockCount += 1
      }
    }
    return (
      resolvedName,
      activityRaw,
      locationRaw,
      warmupCount,
      intervalBlockCount,
      cooldownCount
    )
  }

  func currentStatusForTesting() -> [String: Any] {
    currentStatus()
  }

  func clearUserContextOnSignOutForTesting() -> Bool {
    clearUserContextOnSignOut()
  }

  func setMergedContextForTesting(_ partial: [String: Any]) {
    contextLock.lock()
    for (key, value) in partial {
      mergedContext[key] = value
    }
    contextLock.unlock()
  }

  func mergedContextSnapshotForTesting() -> [String: Any] {
    contextLock.lock()
    let snapshot = mergedContext
    contextLock.unlock()
    return snapshot
  }

  var hasPendingSignOutResetForTesting: Bool {
    contextLock.lock()
    let pending = pendingSignOutReset
    contextLock.unlock()
    return pending
  }

  #if canImport(HealthKit) && canImport(WorkoutKit)
  @available(iOS 17.0, *)
  @discardableResult
  private func scheduleWorkoutKitPlan(from workoutPayload: [String: Any]) async -> Bool {
    let summary = Self.parseWorkoutBlockSummary(workoutPayload)
    let resolvedName = summary.displayName

    let activity: HKWorkoutActivityType = switch summary.activityRaw {
    case "cycling", "bike": .cycling
    case "walking", "walk": .walking
    case "hiking", "hike": .hiking
    default: .running
    }

    let location: HKWorkoutSessionLocationType =
      (summary.locationRaw == "indoor") ? .indoor : .outdoor

    let rawBlocks = workoutPayload["blocks"] as? [[String: Any]] ?? []
    var warmupStep: WorkoutStep?
    var cooldownStep: WorkoutStep?
    var intervalBlocks: [IntervalBlock] = []

    for rawBlock in rawBlocks {
      let purpose = (rawBlock["purpose"] as? String)?.lowercased() ?? "work"
      let stepDict = rawBlock["step"] as? [String: Any] ?? [:]
      let goalDict = stepDict["goal"] as? [String: Any] ?? [:]
      let alertDict = stepDict["alert"] as? [String: Any] ?? [:]
      let iterations = max(
        1,
        (rawBlock["iterations"] as? Int)
          ?? (rawBlock["iterations"] as? Double).map(Int.init)
          ?? 1
      )

      let goal: WorkoutGoal
      switch (goalDict["type"] as? String)?.lowercased() {
      case "distance":
        if let meters = (goalDict["value"] as? Double)
          ?? (goalDict["value"] as? Int).map(Double.init),
          meters > 0
        {
          goal = .distance(meters, .meters)
        } else {
          goal = .open
        }
      case "time":
        if let seconds = (goalDict["value"] as? Double)
          ?? (goalDict["value"] as? Int).map(Double.init),
          seconds > 0
        {
          goal = .time(seconds, .seconds)
        } else {
          goal = .open
        }
      default:
        goal = .open
      }

      let alert: (any WorkoutAlert)?
      switch (alertDict["type"] as? String)?.lowercased() {
      case "heartratezone":
        let minHr = (alertDict["min"] as? Double)
          ?? (alertDict["min"] as? Int).map(Double.init)
        let maxHr = (alertDict["max"] as? Double)
          ?? (alertDict["max"] as? Int).map(Double.init)
        if let lo = minHr, let hi = maxHr, lo > 0, hi >= lo {
          alert = .heartRate(lo...hi)
        } else {
          alert = nil
        }
      case "pace":
        let minSec = (alertDict["minSecondsPerKm"] as? Double)
          ?? (alertDict["minSecondsPerKm"] as? Int).map(Double.init)
        let maxSec = (alertDict["maxSecondsPerKm"] as? Double)
          ?? (alertDict["maxSecondsPerKm"] as? Int).map(Double.init)
        if let fastSec = minSec,
          let slowSec = maxSec,
          let range = Self.speedRangeMetersPerSecond(
            minSecondsPerKm: fastSec,
            maxSecondsPerKm: slowSec
          )
        {
          alert = .speed(range, unit: .metersPerSecond)
        } else {
          alert = nil
        }
      default:
        alert = nil
      }

      if purpose == "warmup" && warmupStep == nil && iterations == 1 {
        warmupStep = WorkoutStep(goal: goal, alert: alert)
      } else if purpose == "cooldown" && cooldownStep == nil && iterations == 1 {
        cooldownStep = WorkoutStep(goal: goal, alert: alert)
      } else {
        let intervalPurpose: IntervalStep.Purpose = (purpose == "recovery") ? .recovery : .work
        let intervalStep = IntervalStep(intervalPurpose, goal: goal, alert: alert)
        intervalBlocks.append(IntervalBlock(steps: [intervalStep], iterations: iterations))
      }
    }

    let customWorkout = CustomWorkout(
      activity: activity,
      location: location,
      displayName: resolvedName,
      warmup: warmupStep,
      blocks: intervalBlocks,
      cooldown: cooldownStep
    )
    let plan = WorkoutPlan(.custom(customWorkout))

    let auth = await WorkoutScheduler.shared.requestAuthorization()
    guard auth == .authorized else { return false }

    let dateFormatter = ISO8601DateFormatter()
    let targetDate = (workoutPayload["scheduledDate"] as? String)
      .flatMap { dateFormatter.date(from: $0) }
      ?? Date()
    let components = Calendar.current.dateComponents(
      [.year, .month, .day, .hour, .minute],
      from: targetDate
    )
    await WorkoutScheduler.shared.schedule(plan, at: components)
    return true
  }
  #endif

  private func clearUserContextOnSignOut() -> Bool {
    contextLock.lock()
    mergedContext.removeAll()
    contextLock.unlock()

    endAllGymRestTimerActivities()

    #if canImport(WorkoutKit)
    if #available(iOS 17.0, *) {
      Task {
        await WorkoutScheduler.shared.removeAllWorkouts()
      }
    }
    #endif

    #if canImport(WatchConnectivity)
    guard WCSession.isSupported() else { return false }
    let session = WCSession.default
    guard session.activationState == .activated else {
      contextLock.lock()
      pendingSignOutReset = true
      contextLock.unlock()
      start()
      return true
    }

    return sendSignOutResetPayload(via: session)
    #else
    return false
    #endif
  }

  #if canImport(WatchConnectivity)
  @discardableResult
  private func sendSignOutResetPayload(via session: WCSession) -> Bool {
    let payload: [String: Any] = [
      "signedOut": true,
      "liveActive": false,
      "isPaused": false,
      "updatedAt": ISO8601DateFormatter().string(from: Date()),
    ]

    for transfer in session.outstandingUserInfoTransfers {
      if (transfer.userInfo["command"] as? String) == "scheduled_workout" {
        transfer.cancel()
      }
    }

    try? session.updateApplicationContext(payload)
    if session.isReachable {
      session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
    }
    session.transferUserInfo(payload)
    return true
  }
  #endif

  private func endAllGymRestTimerActivities() {
    #if canImport(ActivityKit)
    if #available(iOS 16.2, *) {
      Task {
        for activity in Activity<GymRestTimerAttributes>.activities {
          let endedState = GymRestTimerAttributes.ContentState(
            secondsRemaining: 0,
            isCompleted: true
          )
          await activity.end(
            ActivityContent(state: endedState, staleDate: nil),
            dismissalPolicy: .immediate
          )
        }
      }
    }
    #endif
  }

  private func handleGymRestTimerActivity(_ args: [String: Any]) -> Bool {
    #if canImport(ActivityKit)
    if #available(iOS 16.2, *) {
      let exerciseName = (args["exerciseName"] as? String) ?? "Posilovna"
      let seconds = max(0, (args["secondsRemaining"] as? Int) ?? 0)
      let isActive = (args["isActive"] as? Bool) ?? false

      Task {
        if !isActive || seconds == 0 {
          for activity in Activity<GymRestTimerAttributes>.activities {
            let endedState = GymRestTimerAttributes.ContentState(
              secondsRemaining: 0,
              isCompleted: true
            )
            await activity.end(ActivityContent(state: endedState, staleDate: nil), dismissalPolicy: .immediate)
          }
          return
        }

        let endTime = Date().addingTimeInterval(TimeInterval(seconds))
        let state = GymRestTimerAttributes.ContentState(
          secondsRemaining: seconds,
          isCompleted: false
        )
        if let existing = Activity<GymRestTimerAttributes>.activities.first {
          await existing.update(ActivityContent(state: state, staleDate: endTime))
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
          let attrs = GymRestTimerAttributes(
            exerciseName: exerciseName,
            setLabel: "Odpočinek",
            endTime: endTime
          )
          _ = try? Activity.request(
            attributes: attrs,
            content: ActivityContent(state: state, staleDate: endTime),
            pushType: nil
          )
        }
      }
      return true
    }
    #endif
    return false
  }

  private func currentStatus() -> [String: Any] {
    #if canImport(WatchConnectivity)
    guard WCSession.isSupported() else {
      return [
        "isSupported": false,
        "isPaired": false,
        "isWatchAppInstalled": false,
        "isReachable": false,
      ]
    }
    let session = WCSession.default
    let activated = session.activationState == .activated
    return [
      "isSupported": true,
      "isPaired": activated ? session.isPaired : false,
      "isWatchAppInstalled": activated ? session.isWatchAppInstalled : false,
      "isReachable": activated ? session.isReachable : false,
    ]
    #else
    return [
      "isSupported": false,
      "isPaired": false,
      "isWatchAppInstalled": false,
      "isReachable": false,
    ]
    #endif
  }

  private func updateMergedContext(
    with partial: [String: Any],
    sendRealtimeIfReachable: Bool
  ) -> Bool {
    #if canImport(WatchConnectivity)
    guard WCSession.isSupported() else { return false }
    start()

    contextLock.lock()
    for (key, value) in partial {
      mergedContext[key] = value
    }
    let snapshot = mergedContext
    contextLock.unlock()

    let session = WCSession.default
    guard session.activationState == .activated else { return false }
    try? session.updateApplicationContext(snapshot)

    if sendRealtimeIfReachable && session.isReachable {
      session.sendMessage(partial, replyHandler: nil, errorHandler: nil)
    }
    return true
    #else
    return false
    #endif
  }

  private func forwardIncomingWatchPayload(_ payload: [String: Any]) {
    guard !payload.isEmpty, let channel else { return }
    DispatchQueue.main.async {
      channel.invokeMethod("onWatchCommand", arguments: payload)
    }
  }
}

#if canImport(WatchConnectivity)
extension RunCyraWatchBridge: WCSessionDelegate {
  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    if activationState == .activated {
      contextLock.lock()
      let shouldReset = pendingSignOutReset
      pendingSignOutReset = false
      let snapshot = mergedContext
      contextLock.unlock()
      if shouldReset {
        sendSignOutResetPayload(via: session)
      } else if !snapshot.isEmpty {
        try? session.updateApplicationContext(snapshot)
      }
    }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    forwardIncomingWatchPayload(message)
  }

  func session(
    _ session: WCSession,
    didReceiveMessage message: [String: Any],
    replyHandler: @escaping ([String: Any]) -> Void
  ) {
    forwardIncomingWatchPayload(message)
    replyHandler(["ok": true])
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    forwardIncomingWatchPayload(userInfo)
  }
}
#endif

// MARK: - Native CoreBluetooth Heart Rate Monitor Bridge (0x180D / 0x2A37)

final class RunCyraBleHeartRateBridge: NSObject {
  static let shared = RunCyraBleHeartRateBridge()

  private var channel: FlutterMethodChannel?
  private var pendingScanResult: FlutterResult?
  private var scanTimeoutWorkItem: DispatchWorkItem?
  private var wantScanOnPowerOn = false

  #if canImport(CoreBluetooth)
  private let hrServiceUUID = CBUUID(string: "180D")
  private let hrMeasurementUUID = CBUUID(string: "2A37")
  private var centralManager: CBCentralManager?
  private var connectedPeripheral: CBPeripheral?
  #endif

  private override init() {
    super.init()
  }

  func setup(channel: FlutterMethodChannel) {
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(false)
        return
      }
      switch call.method {
      case "scanAndConnect":
        self.startScanAndConnect(result: result)
      case "disconnect":
        self.disconnect()
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func startScanAndConnect(result: @escaping FlutterResult) {
    #if canImport(CoreBluetooth)
    pendingScanResult?(["connected": false])
    pendingScanResult = result
    scanTimeoutWorkItem?.cancel()

    if centralManager == nil {
      centralManager = CBCentralManager(delegate: self, queue: .main)
    }

    guard let centralManager else {
      finishPendingScan(connected: false, deviceName: nil)
      return
    }

    if centralManager.state == .poweredOn {
      beginScanning()
    } else if centralManager.state == .unknown || centralManager.state == .resetting {
      wantScanOnPowerOn = true
    } else {
      finishPendingScan(connected: false, deviceName: nil)
      return
    }

    let timeoutItem = DispatchWorkItem { [weak self] in
      self?.centralManager?.stopScan()
      self?.finishPendingScan(connected: false, deviceName: nil)
    }
    scanTimeoutWorkItem = timeoutItem
    DispatchQueue.main.asyncAfter(deadline: .now() + 8.0, execute: timeoutItem)
    #else
    result(["connected": false])
    #endif
  }

  func disconnect() {
    #if canImport(CoreBluetooth)
    wantScanOnPowerOn = false
    scanTimeoutWorkItem?.cancel()
    centralManager?.stopScan()
    finishPendingScan(connected: false, deviceName: nil)
    if let peripheral = connectedPeripheral {
      peripheral.delegate = nil
      centralManager?.cancelPeripheralConnection(peripheral)
    }
    connectedPeripheral = nil
    #endif
  }

  private func beginScanning() {
    #if canImport(CoreBluetooth)
    wantScanOnPowerOn = false
    centralManager?.scanForPeripherals(
      withServices: [hrServiceUUID],
      options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
    )
    #endif
  }

  private func finishPendingScan(connected: Bool, deviceName: String?) {
    scanTimeoutWorkItem?.cancel()
    scanTimeoutWorkItem = nil
    guard let callback = pendingScanResult else { return }
    pendingScanResult = nil
    var payload: [String: Any] = ["connected": connected]
    if let deviceName {
      payload["deviceName"] = deviceName
    }
    callback(payload)
  }
}

#if canImport(CoreBluetooth)
extension RunCyraBleHeartRateBridge: CBCentralManagerDelegate, CBPeripheralDelegate {
  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    if central.state == .poweredOn && wantScanOnPowerOn {
      beginScanning()
    } else if central.state != .poweredOn &&
      central.state != .unknown &&
      central.state != .resetting {
      finishPendingScan(connected: false, deviceName: nil)
    }
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    central.stopScan()
    connectedPeripheral = peripheral
    peripheral.delegate = self
    central.connect(peripheral, options: nil)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    peripheral.discoverServices([hrServiceUUID])
    finishPendingScan(connected: true, deviceName: peripheral.name ?? "BLE HR Senzor")
  }

  func centralManager(
    _ central: CBCentralManager,
    didFailToConnect peripheral: CBPeripheral,
    error: Error?
  ) {
    connectedPeripheral = nil
    finishPendingScan(connected: false, deviceName: nil)
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard peripheral === connectedPeripheral, error == nil, let services = peripheral.services else { return }
    for service in services where service.uuid == hrServiceUUID {
      peripheral.discoverCharacteristics([hrMeasurementUUID], for: service)
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    guard peripheral === connectedPeripheral, error == nil, let chars = service.characteristics else { return }
    for char in chars where char.uuid == hrMeasurementUUID {
      peripheral.setNotifyValue(true, for: char)
    }
  }

  /// Parses a Bluetooth GATT Heart Rate Measurement (`0x2A37`) payload into
  /// BPM and optional first RR interval in milliseconds.
  static func parseHeartRateMeasurement(_ data: Data) -> (bpm: Int, rrMs: Int?)? {
    guard data.count >= 2 else { return nil }
    let bytes = [UInt8](data)
    let flags = bytes[0]
    let is16Bit = (flags & 0x01) != 0
    let hasEnergyExpended = (flags & 0x08) != 0
    let hasRrInterval = (flags & 0x10) != 0

    var offset = 1
    let bpm: Int
    if is16Bit {
      guard bytes.count >= offset + 2 else { return nil }
      bpm = Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
      offset += 2
    } else {
      bpm = Int(bytes[offset])
      offset += 1
    }

    if hasEnergyExpended {
      guard bytes.count >= offset + 2 else { return nil }
      offset += 2
    }

    var rrMs: Int?
    if hasRrInterval && bytes.count >= offset + 2 {
      let rawRr = Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
      rrMs = Int((Double(rawRr) * 1000.0) / 1024.0)
    }

    return (bpm: bpm, rrMs: rrMs)
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    guard
      peripheral === connectedPeripheral,
      error == nil,
      characteristic.uuid == hrMeasurementUUID,
      let data = characteristic.value,
      let parsed = Self.parseHeartRateMeasurement(data)
    else { return }

    var args: [String: Any] = [
      "bpm": parsed.bpm,
      "deviceName": peripheral.name ?? "BLE HR Senzor",
    ]
    if let rrMs = parsed.rrMs {
      args["rrMs"] = rrMs
    }
    DispatchQueue.main.async { [weak self] in
      self?.channel?.invokeMethod("onHeartRateSample", arguments: args)
    }
  }
}
#endif
