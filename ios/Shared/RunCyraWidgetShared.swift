import Foundation

public enum RunCyraSharedConstants {
  public static let appGroupId = "group.runcyra.surfaces"
  public static let surfacePayloadKey = "widget_surface_payload_v1"
  public static let pendingAppIntentKey = "runcyra_pending_app_intent_v1"
}

public final class RunCyraPendingIntentStore {
  public static let shared = RunCyraPendingIntentStore()
  public var onDispatch: (([String: String]) -> Void)?

  private let lock = NSLock()

  private init() {}

  private func defaults() -> UserDefaults {
    UserDefaults(suiteName: RunCyraSharedConstants.appGroupId) ?? UserDefaults.standard
  }

  public func save(action: String, sport: String?) {
    var payload: [String: String] = ["action": action]
    if let sport, !sport.isEmpty {
      payload["sport"] = sport
    }

    let callback: (([String: String]) -> Void)?
    lock.lock()
    let store = defaults()
    store.set(payload, forKey: RunCyraSharedConstants.pendingAppIntentKey)
    store.synchronize()
    callback = onDispatch
    lock.unlock()

    callback?(payload)
  }

  public func peek() -> [String: String]? {
    lock.lock()
    defer { lock.unlock() }
    return defaults().dictionary(forKey: RunCyraSharedConstants.pendingAppIntentKey) as? [String: String]
      ?? UserDefaults.standard.dictionary(forKey: RunCyraSharedConstants.pendingAppIntentKey) as? [String: String]
  }

  public func consume() -> [String: String]? {
    lock.lock()
    defer { lock.unlock() }
    let payload = defaults().dictionary(forKey: RunCyraSharedConstants.pendingAppIntentKey) as? [String: String]
      ?? UserDefaults.standard.dictionary(forKey: RunCyraSharedConstants.pendingAppIntentKey) as? [String: String]
    defaults().removeObject(forKey: RunCyraSharedConstants.pendingAppIntentKey)
    UserDefaults.standard.removeObject(forKey: RunCyraSharedConstants.pendingAppIntentKey)
    return payload
  }

  public func clear() {
    lock.lock()
    defer { lock.unlock() }
    defaults().removeObject(forKey: RunCyraSharedConstants.pendingAppIntentKey)
    UserDefaults.standard.removeObject(forKey: RunCyraSharedConstants.pendingAppIntentKey)
  }
}

#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.1, *)
public struct RunningActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    public var distanceKm: Double
    public var pace: String
    public var heartRateZone: Int
    public var heartRate: Int
    public var formattedDuration: String
    public var isPaused: Bool
    public var targetPace: String?
    public var currentIntervalLabel: String?
    public var latestCheer: String?

    public init(
      distanceKm: Double,
      pace: String,
      heartRateZone: Int,
      heartRate: Int,
      formattedDuration: String,
      isPaused: Bool,
      targetPace: String? = nil,
      currentIntervalLabel: String? = nil,
      latestCheer: String? = nil
    ) {
      self.distanceKm = distanceKm
      self.pace = pace
      self.heartRateZone = heartRateZone
      self.heartRate = heartRate
      self.formattedDuration = formattedDuration
      self.isPaused = isPaused
      self.targetPace = targetPace
      self.currentIntervalLabel = currentIntervalLabel
      self.latestCheer = latestCheer
    }
  }

  public var activityType: String
  public var athleteName: String
  public var startTime: Date

  public init(activityType: String, athleteName: String, startTime: Date) {
    self.activityType = activityType
    self.athleteName = athleteName
    self.startTime = startTime
  }
}

@available(iOS 16.1, *)
public struct GymRestTimerAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    public var secondsRemaining: Int
    public var isCompleted: Bool

    public init(secondsRemaining: Int, isCompleted: Bool) {
      self.secondsRemaining = secondsRemaining
      self.isCompleted = isCompleted
    }
  }

  public var exerciseName: String
  public var setLabel: String
  public var endTime: Date

  public init(exerciseName: String, setLabel: String, endTime: Date) {
    self.exerciseName = exerciseName
    self.setLabel = setLabel
    self.endTime = endTime
  }
}
#endif
