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
}
