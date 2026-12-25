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

    #if canImport(WorkoutKit)
    if #available(iOS 17.0, *) {
      Task {
        _ = try? await WorkoutScheduler.shared.requestAuthorization()
      }
    }
    #endif

    return updated
  }

  private func clearUserContextOnSignOut() -> Bool {
    contextLock.lock()
    mergedContext.removeAll()
    contextLock.unlock()

    endAllGymRestTimerActivities()

    #if canImport(WatchConnectivity)
    guard WCSession.isSupported() else { return false }
    start()

    let session = WCSession.default
    let payload: [String: Any] = [
      "signedOut": true,
      "liveActive": false,
      "isPaused": false,
      "updatedAt": ISO8601DateFormatter().string(from: Date()),
    ]
    guard session.activationState == .activated else { return false }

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
    #else
    return false
    #endif
  }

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
      let snapshot = mergedContext
      contextLock.unlock()
      if !snapshot.isEmpty {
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
    if let peripheral = connectedPeripheral {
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
    guard error == nil, let services = peripheral.services else { return }
    for service in services where service.uuid == hrServiceUUID {
      peripheral.discoverCharacteristics([hrMeasurementUUID], for: service)
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    guard error == nil, let chars = service.characteristics else { return }
    for char in chars where char.uuid == hrMeasurementUUID {
      peripheral.setNotifyValue(true, for: char)
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    guard
      error == nil,
      characteristic.uuid == hrMeasurementUUID,
      let data = characteristic.value,
      data.count >= 2
    else { return }

    let bytes = [UInt8](data)
    let flags = bytes[0]
    let is16Bit = (flags & 0x01) != 0
    let hasEnergyExpended = (flags & 0x08) != 0
    let hasRrInterval = (flags & 0x10) != 0

    var offset = 1
    let bpm: Int
    if is16Bit {
      guard bytes.count >= offset + 2 else { return }
      bpm = Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
      offset += 2
    } else {
      bpm = Int(bytes[offset])
      offset += 1
    }

    if hasEnergyExpended {
      offset += 2
    }

    var rrMs: Int?
    if hasRrInterval && bytes.count >= offset + 2 {
      let rawRr = Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
      rrMs = Int((Double(rawRr) * 1000.0) / 1024.0)
    }

    var args: [String: Any] = [
      "bpm": bpm,
      "deviceName": peripheral.name ?? "BLE HR Senzor",
    ]
    if let rrMs {
      args["rrMs"] = rrMs
    }
    DispatchQueue.main.async { [weak self] in
      self?.channel?.invokeMethod("onHeartRateSample", arguments: args)
    }
  }
}
#endif
