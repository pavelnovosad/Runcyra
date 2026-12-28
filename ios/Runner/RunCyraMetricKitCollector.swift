import CryptoKit
import Foundation
#if canImport(MetricKit)
import MetricKit
#endif

/// Collects Apple MetricKit performance metrics and crash/hang diagnostic
/// payloads durably into an app-owned outbox directory without blocking UI.
final class RunCyraMetricKitCollector: NSObject {
  static let shared = RunCyraMetricKitCollector()

  private let queue = DispatchQueue(
    label: "com.athletics.athleticsApp.metrickit",
    qos: .utility
  )
  private let maxFilesPerKind = 25
  private var isStarted = false

  private override init() {
    super.init()
  }

  func start() {
    queue.async { [weak self] in
      guard let self, !self.isStarted else { return }
      self.isStarted = true
      self.hardenExistingOutboxUnlocked()
      #if canImport(MetricKit)
      let manager = MXMetricManager.shared
      manager.add(self)
      self.persistMetricPayloads(manager.pastPayloads)
      self.persistDiagnosticPayloads(manager.pastDiagnosticPayloads)
      #endif
    }
  }

  /// Test entry point for verifying outbox file protection and backup exclusion.
  func persistRawPayloadForTesting(_ data: Data, prefix: String) {
    queue.sync {
      persistRawPayload(data, prefix: prefix)
    }
  }

  func readSummaryAsync(completion: @escaping ([String: Any]) -> Void) {
    queue.async { [weak self] in
      guard let self else {
        completion([:])
        return
      }
      completion(self.readSummaryUnlocked())
    }
  }

  func clearOutboxAsync(completion: @escaping (Bool) -> Void) {
    queue.async { [weak self] in
      guard let self else {
        completion(false)
        return
      }
      completion(self.clearOutboxUnlocked())
    }
  }

  func readSummary() -> [String: Any] {
    queue.sync {
      readSummaryUnlocked()
    }
  }

  private func readSummaryUnlocked() -> [String: Any] {
      let dir = outboxDirectoryURL()
      let files = listOutboxFiles(in: dir)
      var metricReportCount = 0
      var diagnosticReportCount = 0
      var crashDiagnosticCount = 0
      var hangDiagnosticCount = 0
      var cpuExceptionCount = 0
      var diskWriteExceptionCount = 0
      var latestDate: Date?

      for url in files {
        let name = url.lastPathComponent
        if let modDate = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
          .contentModificationDate
        {
          if latestDate == nil || modDate > latestDate! {
            latestDate = modDate
          }
        }
        if name.hasPrefix("metric_") {
          metricReportCount += 1
        } else if name.hasPrefix("diag_") {
          diagnosticReportCount += 1
          if let data = try? Data(contentsOf: url),
             let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
          {
            crashDiagnosticCount += (json["crashDiagnostics"] as? [Any])?.count ?? 0
            hangDiagnosticCount += (json["hangDiagnostics"] as? [Any])?.count ?? 0
            cpuExceptionCount += (json["cpuExceptionDiagnostics"] as? [Any])?.count ?? 0
            diskWriteExceptionCount +=
              (json["diskWriteExceptionDiagnostics"] as? [Any])?.count ?? 0
          }
        }
      }

      let lastReceivedAt = latestDate.map { ISO8601DateFormatter().string(from: $0) } ?? ""
      #if canImport(MetricKit)
      let isSupported = true
      #else
      let isSupported = false
      #endif

      return [
        "isSupported": isSupported,
        "metricReportCount": metricReportCount,
        "diagnosticReportCount": diagnosticReportCount,
        "crashDiagnosticCount": crashDiagnosticCount,
        "hangDiagnosticCount": hangDiagnosticCount,
        "cpuExceptionCount": cpuExceptionCount,
        "diskWriteExceptionCount": diskWriteExceptionCount,
        "lastReceivedAt": lastReceivedAt,
        "outboxDirectory": dir?.path ?? "",
      ]
  }

  func clearOutbox() -> Bool {
    queue.sync {
      clearOutboxUnlocked()
    }
  }

  private func clearOutboxUnlocked() -> Bool {
      guard let dir = outboxDirectoryURL() else { return false }
      let files = listOutboxFiles(in: dir)
      var allDeleted = true
      for file in files {
        do {
          try FileManager.default.removeItem(at: file)
        } catch {
          allDeleted = false
        }
      }
      return allDeleted
  }

  private func applyProtectionAndBackupExclusion(to url: URL) {
    var resourceURL = url
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? resourceURL.setResourceValues(values)
    try? FileManager.default.setAttributes(
      [.protectionKey: FileProtectionType.completeUnlessOpen],
      ofItemAtPath: url.path
    )
  }

  private func hardenExistingOutboxUnlocked() {
    guard let dir = outboxDirectoryURL() else { return }
    for file in listOutboxFiles(in: dir) {
      applyProtectionAndBackupExclusion(to: file)
    }
  }

  private func outboxDirectoryURL() -> URL? {
    guard
      let appSupport = FileManager.default.urls(
        for: .applicationSupportDirectory,
        in: .userDomainMask
      ).first
    else {
      return nil
    }
    let dir = appSupport.appendingPathComponent("RunCyraMetricKitOutbox", isDirectory: true)
    if !FileManager.default.fileExists(atPath: dir.path) {
      try? FileManager.default.createDirectory(
        at: dir,
        withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.completeUnlessOpen]
      )
    }
    applyProtectionAndBackupExclusion(to: dir)
    return dir
  }

  private func listOutboxFiles(in dir: URL?) -> [URL] {
    guard let dir else { return [] }
    let urls =
      (try? FileManager.default.contentsOfDirectory(
        at: dir,
        includingPropertiesForKeys: [.contentModificationDateKey],
        options: [.skipsHiddenFiles]
      )) ?? []
    return urls.filter { $0.pathExtension == "json" }
  }

  fileprivate func persistRawPayload(_ data: Data, prefix: String) {
    guard !data.isEmpty, let dir = outboxDirectoryURL() else { return }
    let digest = SHA256.hash(data: data)
    let hexPrefix = digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    let targetURL = dir.appendingPathComponent("\(prefix)\(hexPrefix).json")
    if !FileManager.default.fileExists(atPath: targetURL.path) {
      try? data.write(to: targetURL, options: [.atomic, .completeFileProtectionUnlessOpen])
    }
    applyProtectionAndBackupExclusion(to: targetURL)
    pruneOldFiles(in: dir, prefix: prefix)
  }

  private func pruneOldFiles(in dir: URL, prefix: String) {
    let matching = listOutboxFiles(in: dir)
      .filter { $0.lastPathComponent.hasPrefix(prefix) }
      .sorted { lhs, rhs in
        let lDate =
          (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
          ?? .distantPast
        let rDate =
          (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
          ?? .distantPast
        return lDate > rDate
      }
    if matching.count > maxFilesPerKind {
      for stale in matching.dropFirst(maxFilesPerKind) {
        try? FileManager.default.removeItem(at: stale)
      }
    }
  }
}

#if canImport(MetricKit)
extension RunCyraMetricKitCollector: MXMetricManagerSubscriber {
  func didReceive(_ payloads: [MXMetricPayload]) {
    queue.async { [weak self] in
      self?.persistMetricPayloads(payloads)
    }
  }

  func didReceive(_ payloads: [MXDiagnosticPayload]) {
    queue.async { [weak self] in
      self?.persistDiagnosticPayloads(payloads)
    }
  }

  fileprivate func persistMetricPayloads(_ payloads: [MXMetricPayload]) {
    for payload in payloads {
      persistRawPayload(payload.jsonRepresentation(), prefix: "metric_")
    }
  }

  fileprivate func persistDiagnosticPayloads(_ payloads: [MXDiagnosticPayload]) {
    for payload in payloads {
      persistRawPayload(payload.jsonRepresentation(), prefix: "diag_")
    }
  }
}
#endif
