import Foundation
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
}
