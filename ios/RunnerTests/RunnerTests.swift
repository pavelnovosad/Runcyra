import Foundation
import UIKit
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {

  func testMetricKitCollectorSummaryStructureAndClearOutbox() {
    let collector = RunCyraMetricKitCollector.shared
    _ = collector.clearOutbox()

    let summary = collector.readSummary()
    let expectedKeys = [
      "isSupported",
      "metricReportCount",
      "diagnosticReportCount",
      "crashDiagnosticCount",
      "hangDiagnosticCount",
      "cpuExceptionCount",
      "diskWriteExceptionCount",
      "lastReceivedAt",
      "outboxDirectory",
    ]
    for key in expectedKeys {
      XCTAssertNotNil(summary[key], "Missing expected MetricKit summary key: \(key)")
    }

    XCTAssertEqual(summary["metricReportCount"] as? Int, 0)
    XCTAssertEqual(summary["diagnosticReportCount"] as? Int, 0)
    XCTAssertEqual(summary["crashDiagnosticCount"] as? Int, 0)
    XCTAssertEqual(summary["hangDiagnosticCount"] as? Int, 0)
    XCTAssertEqual(summary["cpuExceptionCount"] as? Int, 0)
    XCTAssertEqual(summary["diskWriteExceptionCount"] as? Int, 0)
    XCTAssertTrue(summary["lastReceivedAt"] is String)
    XCTAssertFalse((summary["outboxDirectory"] as? String ?? "").isEmpty)
  }

  func testMetricKitOutboxExcludesBackupAndAppliesFileProtection() throws {
    let collector = RunCyraMetricKitCollector.shared
    _ = collector.clearOutbox()
    defer { _ = collector.clearOutbox() }

    let sample = Data(#"{"hangDiagnostics":[]}"#.utf8)
    collector.persistRawPayloadForTesting(sample, prefix: "diag_")

    let summary = collector.readSummary()
    XCTAssertEqual(summary["diagnosticReportCount"] as? Int, 1)
    let outboxPath = try XCTUnwrap(summary["outboxDirectory"] as? String)
    let dirURL = URL(fileURLWithPath: outboxPath, isDirectory: true)
    let dirValues = try dirURL.resourceValues(forKeys: [.isExcludedFromBackupKey])
    XCTAssertEqual(dirValues.isExcludedFromBackup, true)

    let files = try FileManager.default.contentsOfDirectory(
      at: dirURL,
      includingPropertiesForKeys: [.isExcludedFromBackupKey],
      options: [.skipsHiddenFiles]
    ).filter { $0.pathExtension == "json" }
    XCTAssertEqual(files.count, 1)
    let fileValues = try files[0].resourceValues(forKeys: [.isExcludedFromBackupKey])
    XCTAssertEqual(fileValues.isExcludedFromBackup, true)

    #if !targetEnvironment(simulator)
    let attrs = try FileManager.default.attributesOfItem(atPath: files[0].path)
    XCTAssertEqual(
      attrs[.protectionKey] as? FileProtectionType,
      .completeUnlessOpen
    )
    #endif
  }

  func testWatchBridgeSingletonAndAppBundleIdentity() {
    XCTAssertTrue(RunCyraWatchBridge.shared === RunCyraWatchBridge.shared)
    XCTAssertFalse((Bundle.main.bundleIdentifier ?? "").isEmpty)
    XCTAssertNotNil(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString"))
  }

  func testWatchBridgeSpeedRangeMetersPerSecondConversionAndGuards() {
    let valid = RunCyraWatchBridge.speedRangeMetersPerSecond(
      minSecondsPerKm: 240,
      maxSecondsPerKm: 300
    )
    XCTAssertNotNil(valid)
    XCTAssertEqual(valid!.lowerBound, 1000.0 / 300.0, accuracy: 0.0001)
    XCTAssertEqual(valid!.upperBound, 1000.0 / 240.0, accuracy: 0.0001)

    XCTAssertNil(
      RunCyraWatchBridge.speedRangeMetersPerSecond(minSecondsPerKm: 0, maxSecondsPerKm: 300)
    )
    XCTAssertNil(
      RunCyraWatchBridge.speedRangeMetersPerSecond(minSecondsPerKm: 320, maxSecondsPerKm: 280)
    )
    XCTAssertNil(
      RunCyraWatchBridge.speedRangeMetersPerSecond(
        minSecondsPerKm: .infinity,
        maxSecondsPerKm: 300
      )
    )
  }

  func testWatchBridgeWorkoutBlockSummaryDefaultsAndClassification() {
    let payload: [String: Any] = [
      "displayName": "  Threshold 4x5m  ",
      "activityType": "Running",
      "location": "Outdoor",
      "blocks": [
        ["purpose": "warmUp", "iterations": 1],
        ["purpose": "work", "iterations": 4],
        ["purpose": "recovery", "iterations": 4],
        ["purpose": "warmUp", "iterations": 1],
        ["purpose": "coolDown", "iterations": 1],
      ],
    ]
    let summary = RunCyraWatchBridge.parseWorkoutBlockSummary(payload)
    XCTAssertEqual(summary.displayName, "Threshold 4x5m")
    XCTAssertEqual(summary.activityRaw, "running")
    XCTAssertEqual(summary.locationRaw, "outdoor")
    XCTAssertEqual(summary.warmupCount, 1)
    XCTAssertEqual(summary.intervalBlockCount, 3)
    XCTAssertEqual(summary.cooldownCount, 1)

    let empty = RunCyraWatchBridge.parseWorkoutBlockSummary([:])
    XCTAssertEqual(empty.displayName, "Runcyra Workout")
    XCTAssertEqual(empty.activityRaw, "running")
    XCTAssertEqual(empty.locationRaw, "outdoor")
    XCTAssertEqual(empty.warmupCount, 0)
    XCTAssertEqual(empty.intervalBlockCount, 0)
    XCTAssertEqual(empty.cooldownCount, 0)
  }

  func testWatchBridgeStatusShapeContainsExpectedKeys() {
    let status = RunCyraWatchBridge.shared.currentStatusForTesting()
    for key in ["isSupported", "isPaired", "isWatchAppInstalled", "isReachable"] {
      XCTAssertTrue(status[key] is Bool, "Expected Bool for status key: \(key)")
    }
  }

  func testWatchBridgeSignOutClearsMergedContext() {
    let bridge = RunCyraWatchBridge.shared
    bridge.setMergedContextForTesting([
      "userId": "user-test-521",
      "sessionEpoch": 42,
      "recoveryScore": 88,
    ])
    XCTAssertEqual(bridge.mergedContextSnapshotForTesting()["userId"] as? String, "user-test-521")

    _ = bridge.clearUserContextOnSignOutForTesting()
    XCTAssertTrue(bridge.mergedContextSnapshotForTesting().isEmpty)
  }

  func testWatchBridgeDeferredSignOutResetStateAndClear() {
    let bridge = RunCyraWatchBridge.shared
    bridge.setMergedContextForTesting([
      "userId": "user-deferred-531",
      "sessionEpoch": 9,
      "scheduledWorkout": ["displayName": "Tempo 20m"],
    ])
    XCTAssertEqual(bridge.mergedContextSnapshotForTesting()["sessionEpoch"] as? Int, 9)

    _ = bridge.clearUserContextOnSignOutForTesting()
    XCTAssertTrue(bridge.mergedContextSnapshotForTesting().isEmpty)
    // Calling sign-out again is idempotent and leaves context empty.
    _ = bridge.clearUserContextOnSignOutForTesting()
    XCTAssertTrue(bridge.mergedContextSnapshotForTesting().isEmpty)
    let status = bridge.currentStatusForTesting()
    let isSupported = status["isSupported"] as? Bool ?? false
    if !isSupported {
      XCTAssertFalse(bridge.hasPendingSignOutResetForTesting)
    }
  }

  func testBleHeartRateParser8BitWithAndWithoutRr() {
    // flags=0x00 (8-bit BPM), bpm=148
    let simple = RunCyraBleHeartRateBridge.parseHeartRateMeasurement(Data([0x00, 148]))
    XCTAssertEqual(simple?.bpm, 148)
    XCTAssertNil(simple?.rrMs)

    // flags=0x10 (8-bit BPM + RR interval), bpm=162, rr=1024 (1000 ms)
    let withRr = RunCyraBleHeartRateBridge.parseHeartRateMeasurement(
      Data([0x10, 162, 0x00, 0x04])
    )
    XCTAssertEqual(withRr?.bpm, 162)
    XCTAssertEqual(withRr?.rrMs, 1000)
  }

  func testBleHeartRateParser16BitWithEnergyExpendedAndRr() {
    // flags=0x19 (16-bit BPM + Energy Expended + RR), bpm=260 (0x0104), energy=500, rr=512 (500 ms)
    let data = Data([0x19, 0x04, 0x01, 0xF4, 0x01, 0x00, 0x02])
    let parsed = RunCyraBleHeartRateBridge.parseHeartRateMeasurement(data)
    XCTAssertEqual(parsed?.bpm, 260)
    XCTAssertEqual(parsed?.rrMs, 500)
  }

  func testBleHeartRateParserRejectsEmptyAndTruncatedPayloads() {
    XCTAssertNil(RunCyraBleHeartRateBridge.parseHeartRateMeasurement(Data()))
    XCTAssertNil(RunCyraBleHeartRateBridge.parseHeartRateMeasurement(Data([0x00])))
    // 16-bit flag set, only 1 byte follows
    XCTAssertNil(RunCyraBleHeartRateBridge.parseHeartRateMeasurement(Data([0x01, 0x80])))
    // Energy expended flag set, missing 2 energy bytes
    XCTAssertNil(RunCyraBleHeartRateBridge.parseHeartRateMeasurement(Data([0x08, 120, 0x01])))
  }

  func testPrivacySnapshotGuardShowsAndHidesSynchronously() {
    let testWindow = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    PrivacySnapshotGuard.hide()
    XCTAssertFalse(PrivacySnapshotGuard.isProtectedForTesting())

    PrivacySnapshotGuard.show(in: testWindow)
    XCTAssertTrue(PrivacySnapshotGuard.isProtectedForTesting())
    XCTAssertEqual(testWindow.subviews.count, 1)
    XCTAssertTrue(testWindow.subviews.first is UIVisualEffectView)

    PrivacySnapshotGuard.hide()
    XCTAssertFalse(PrivacySnapshotGuard.isProtectedForTesting())
    XCTAssertTrue(testWindow.subviews.isEmpty)
  }
}
