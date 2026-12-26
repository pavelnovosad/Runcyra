import Flutter
import UIKit
#if canImport(AppTrackingTransparency)
import AppTrackingTransparency
#endif
#if canImport(flutter_unity_widget_2)
import flutter_unity_widget_2
#endif
import BackgroundTasks
import workmanager_apple
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(AppIntents)
import AppIntents
#endif
#if canImport(Vision)
import Vision
#endif
#if canImport(ImageIO)
import ImageIO
#endif

enum PrivacySnapshotGuard {
  private static var coverView: UIVisualEffectView?
  private static var isObserving = false
  private static var isInactive = false
  private static var isCaptured = false

  /// Registers UIScene, UIApplication, and screen-capture observers so snapshot
  /// protection stays active even when UIKit uses FlutterSceneDelegate.
  static func startObserving() {
    guard !isObserving else { return }
    isObserving = true

    let center = NotificationCenter.default
    center.addObserver(
      forName: UIScene.willDeactivateNotification,
      object: nil,
      queue: .main
    ) { notification in
      isInactive = true
      let scene = notification.object as? UIWindowScene
      syncState(preferredWindow: keyWindow(in: scene))
    }
    center.addObserver(
      forName: UIScene.didEnterBackgroundNotification,
      object: nil,
      queue: .main
    ) { notification in
      isInactive = true
      let scene = notification.object as? UIWindowScene
      syncState(preferredWindow: keyWindow(in: scene))
    }
    center.addObserver(
      forName: UIScene.didActivateNotification,
      object: nil,
      queue: .main
    ) { notification in
      isInactive = false
      let scene = notification.object as? UIWindowScene
      isCaptured = scene?.screen.isCaptured ?? isAnySceneCaptured()
      syncState(preferredWindow: keyWindow(in: scene))
    }
    center.addObserver(
      forName: UIApplication.willResignActiveNotification,
      object: nil,
      queue: .main
    ) { _ in
      isInactive = true
      syncState(preferredWindow: nil)
    }
    center.addObserver(
      forName: UIApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { _ in
      isInactive = false
      isCaptured = isAnySceneCaptured()
      syncState(preferredWindow: nil)
    }
    center.addObserver(
      forName: UIScreen.capturedDidChangeNotification,
      object: nil,
      queue: .main
    ) { notification in
      if let screen = notification.object as? UIScreen {
        isCaptured = screen.isCaptured
      } else {
        isCaptured = isAnySceneCaptured()
      }
      syncState(preferredWindow: nil)
    }

    isCaptured = isAnySceneCaptured()
    if isCaptured {
      syncState(preferredWindow: nil)
    }
  }

  static func isProtectedForTesting() -> Bool {
    coverView?.superview != nil
  }

  private static func isAnySceneCaptured() -> Bool {
    UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .contains { $0.screen.isCaptured }
  }

  private static func keyWindow(in preferredScene: UIWindowScene?) -> UIWindow? {
    if let preferredScene,
      let window = preferredScene.windows.first(where: \.isKeyWindow)
        ?? preferredScene.windows.first
    {
      return window
    }
    return UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)
      ?? UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first
  }

  private static func syncState(preferredWindow: UIWindow?) {
    if isInactive || isCaptured {
      show(in: preferredWindow ?? keyWindow(in: nil))
    } else {
      hide()
    }
  }

  /// Synchronously attaches a blurred cover view to prevent sensitive health/biometric
  /// frames from appearing in iOS app-switcher snapshots or live screen recordings.
  static func show(in window: UIWindow?) {
    guard let window else { return }
    if let existing = coverView {
      if existing.superview !== window {
        existing.frame = window.bounds
        window.addSubview(existing)
      }
      return
    }
    let effect = UIBlurEffect(style: .systemChromeMaterialDark)
    let blurView = UIVisualEffectView(effect: effect)
    blurView.frame = window.bounds
    blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    blurView.accessibilityLabel = "Runcyra Privacy Shield"

    let label = UILabel()
    label.text = "RUNCYRA"
    label.font = UIFont.systemFont(ofSize: 22, weight: .black)
    label.textColor = UIColor.white.withAlphaComponent(0.92)
    label.translatesAutoresizingMaskIntoConstraints = false
    blurView.contentView.addSubview(label)
    NSLayoutConstraint.activate([
      label.centerXAnchor.constraint(equalTo: blurView.contentView.centerXAnchor),
      label.centerYAnchor.constraint(equalTo: blurView.contentView.centerYAnchor),
    ])

    window.addSubview(blurView)
    coverView = blurView
  }

  static func hide() {
    coverView?.removeFromSuperview()
    coverView = nil
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let galleryChannel = "runcyra/gallery"
  private let unityRuntimeChannel = "runcyra/unity_runtime"
  private let unityBridgeSecurityChannel = "com.runcyra.unity_bridge_security"
  private let nativeSurfaceChannel = "runcyra/native_surfaces"
  private let liveActivityChannel = "runcyra/live_activity"
  private let privacyChannel = "runcyra/privacy"
  private let appIntentsChannel = "runcyra/app_intents"
  private let ocrChannel = "runcyra/ocr"
  private let metricKitChannel = "runcyra/metrickit"
  private let watchConnectivityChannel = "runcyra/watch_connectivity"
  private let bleHrChannel = "runcyra/ble_hr"
  private var registeredEngineIds = Set<ObjectIdentifier>()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    #if canImport(flutter_unity_widget_2)
    InitUnityIntegrationWithOptions(
      argc: CommandLine.argc,
      argv: CommandLine.unsafeArgv,
      launchOptions
    )
    #endif
    
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    WorkmanagerPlugin.registerPeriodicTask(withIdentifier: "com.runcyra.periodicHealthSync", frequency: nil)
    RunCyraMetricKitCollector.shared.start()
    RunCyraWatchBridge.shared.start()
    PrivacySnapshotGuard.startObserving()

    let flutterResult = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    registerCustomChannels(with: self)
    return flutterResult
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    super.applicationWillResignActive(application)
    let activeWindow = window ?? application.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)
    PrivacySnapshotGuard.show(in: activeWindow)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    super.applicationDidBecomeActive(application)
    PrivacySnapshotGuard.hide()
    AppIntentActionBridge.shared.flushPendingToChannel()
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerCustomChannels(with: engineBridge.pluginRegistry)
  }

  private func registerCustomChannels(with registry: FlutterPluginRegistry) {
    guard !registry.hasPlugin("AthleticsGalleryChannel") else { return }
    let registryId = ObjectIdentifier(registry as AnyObject)
    guard !registeredEngineIds.contains(registryId) else { return }
    registeredEngineIds.insert(registryId)

    if let registrar = registry.registrar(forPlugin: "AthleticsGalleryChannel") {
      let channel = FlutterMethodChannel(
        name: galleryChannel,
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        if call.method != "saveImageToGallery" {
          result(FlutterMethodNotImplemented)
          return
        }

        guard
          let args = call.arguments as? [String: Any],
          let typedData = args["bytes"] as? FlutterStandardTypedData
        else {
          result(
            FlutterError(
              code: "missing_bytes",
              message: "Image bytes are missing.",
              details: nil
            )
          )
          return
        }

        let rawBytes = typedData.data
        DispatchQueue.global(qos: .userInitiated).async {
          guard let image = UIImage(data: rawBytes) else {
            DispatchQueue.main.async {
              result(
                FlutterError(
                  code: "missing_bytes",
                  message: "Image bytes are invalid.",
                  details: nil
                )
              )
            }
            return
          }
          DispatchQueue.main.async {
            ImageSaver.shared.save(image: image, result: result)
          }
        }
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsUnityRuntimeChannel") {
      let channel = FlutterMethodChannel(
        name: unityRuntimeChannel,
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        if call.method != "isUnityRuntimeAvailable" {
          result(FlutterMethodNotImplemented)
          return
        }

        #if targetEnvironment(simulator)
        result(false)
        #else
        let frameworkPath = Bundle.main.bundlePath + "/Frameworks/UnityFramework.framework"
        let frameworkBinaryPath = frameworkPath + "/UnityFramework"
        let hasFramework = FileManager.default.fileExists(atPath: frameworkBinaryPath)
        let hasData = Bundle.main.path(forResource: "globalgamemanagers", ofType: nil, inDirectory: "Data") != nil
        result(hasFramework && hasData && Bundle(path: frameworkPath) != nil)
        #endif
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsUnityBridgeSecurityChannel") {
      let channel = FlutterMethodChannel(
        name: unityBridgeSecurityChannel,
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        if call.method != "setBridgeHmacKey" {
          result(FlutterMethodNotImplemented)
          return
        }
        guard
          let args = call.arguments as? [String: Any],
          let key = (args["key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !key.isEmpty
        else {
          result(
            FlutterError(
              code: "invalid_key",
              message: "Bridge HMAC key must be a non-empty string.",
              details: nil
            )
          )
          return
        }
        setenv("RUNCYRA_UNITY_HMAC_KEY", key, 0)
        result(true)
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsNativeSurfaceChannel") {
      let channel = FlutterMethodChannel(
        name: nativeSurfaceChannel,
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self else {
          result(
            FlutterError(
              code: "channel_unavailable",
              message: "Native surface channel is unavailable.",
              details: nil
            )
          )
          return
        }

        switch call.method {
        case "exportSurfacePayload":
          guard let payload = call.arguments as? [String: Any] else {
            result(
              FlutterError(
                code: "invalid_payload",
                message: "Widget payload is missing.",
                details: nil
              )
            )
            return
          }
          result(self.surfaceStore.export(payload: payload))
        case "readSurfaceStatus":
          result(self.surfaceStore.readStatus())
        case "clearSurfacePayload":
          self.surfaceStore.clearPayload()
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsLiveActivityChannel") {
      let channel = FlutterMethodChannel(
        name: liveActivityChannel,
        binaryMessenger: registrar.messenger()
      )
      if #available(iOS 16.1, *) {
        RunningLiveActivityManager.shared.setup(channel: channel)
      } else {
        channel.setMethodCallHandler { call, result in
          if call.method == "isSupported" {
            result(false)
          } else {
            result(FlutterMethodNotImplemented)
          }
        }
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsPrivacyChannel") {
      let channel = FlutterMethodChannel(
        name: privacyChannel,
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "trackingAuthorizationStatus":
          if #available(iOS 14.0, *) {
            #if canImport(AppTrackingTransparency)
            result(Int(ATTrackingManager.trackingAuthorizationStatus.rawValue))
            #else
            result(3)
            #endif
          } else {
            result(3)
          }
        case "requestTrackingAuthorization":
          if #available(iOS 14.0, *) {
            #if canImport(AppTrackingTransparency)
            DispatchQueue.main.async {
              let current = ATTrackingManager.trackingAuthorizationStatus
              if current == .notDetermined {
                ATTrackingManager.requestTrackingAuthorization { status in
                  DispatchQueue.main.async {
                    result(Int(status.rawValue))
                  }
                }
              } else {
                result(Int(current.rawValue))
              }
            }
            #else
            result(3)
            #endif
          } else {
            result(3)
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsAppIntentsChannel") {
      let channel = FlutterMethodChannel(
        name: appIntentsChannel,
        binaryMessenger: registrar.messenger()
      )
      AppIntentActionBridge.shared.attach(channel: channel)
      channel.setMethodCallHandler { call, result in
        if call.method == "consumePendingIntent" {
          result(AppIntentActionBridge.shared.consumePendingAction())
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsOcrChannel") {
      let channel = FlutterMethodChannel(
        name: ocrChannel,
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard call.method == "recognizeText" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard
          let args = call.arguments as? [String: Any],
          let path = args["path"] as? String,
          !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
          result(
            FlutterError(
              code: "invalid_args",
              message: "Chybí cesta k obrázku pro OCR.",
              details: nil
            )
          )
          return
        }
        guard let self else {
          result(
            FlutterError(
              code: "unavailable",
              message: "OCR služba není dostupná.",
              details: nil
            )
          )
          return
        }
        self.recognizeTextWithVision(atPath: path, result: result)
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsMetricKitChannel") {
      let channel = FlutterMethodChannel(
        name: metricKitChannel,
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "getSummary":
          RunCyraMetricKitCollector.shared.readSummaryAsync { summary in
            DispatchQueue.main.async {
              result(summary)
            }
          }
        case "clearOutbox":
          RunCyraMetricKitCollector.shared.clearOutboxAsync { ok in
            DispatchQueue.main.async {
              result(ok)
            }
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsWatchConnectivityChannel") {
      let channel = FlutterMethodChannel(
        name: watchConnectivityChannel,
        binaryMessenger: registrar.messenger()
      )
      RunCyraWatchBridge.shared.setup(channel: channel)
    }
    if let registrar = registry.registrar(forPlugin: "AthleticsBleHrChannel") {
      let channel = FlutterMethodChannel(
        name: bleHrChannel,
        binaryMessenger: registrar.messenger()
      )
      RunCyraBleHeartRateBridge.shared.setup(channel: channel)
    }
  }

  private func recognizeTextWithVision(
    atPath path: String,
    result: @escaping FlutterResult
  ) {
    #if canImport(Vision)
    DispatchQueue.global(qos: .userInitiated).async {
      guard
        let image = UIImage(contentsOfFile: path),
        let cgImage = image.cgImage
      else {
        DispatchQueue.main.async {
          result(
            FlutterError(
              code: "invalid_image",
              message: "Obrázek se nepodařilo načíst pro rozpoznávání textu.",
              details: nil
            )
          )
        }
        return
      }
      let orientation = CGImagePropertyOrientation(image.imageOrientation)
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .accurate
      request.usesLanguageCorrection = true
      request.recognitionLanguages = ["cs-CZ", "en-US", "de-DE"]

      do {
        let handler = VNImageRequestHandler(
          cgImage: cgImage,
          orientation: orientation,
          options: [:]
        )
        try handler.perform([request])
        let observations = request.results ?? []
        let lines = observations.compactMap { $0.topCandidates(1).first?.string }
        let joined = lines.joined(separator: "\n")
        DispatchQueue.main.async {
          result(joined)
        }
      } catch {
        DispatchQueue.main.async {
          result(
            FlutterError(
              code: "vision_ocr_failed",
              message: error.localizedDescription,
              details: nil
            )
          )
        }
      }
    }
    #else
    result(
      FlutterError(
        code: "vision_unavailable",
        message: "Apple Vision OCR není na této platformě k dispozici.",
        details: nil
      )
    )
    #endif
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.scheme == "runcyra" && url.host == "run" {
      AppIntentActionBridge.shared.dispatch(
        action: "start_recording",
        sport: "running"
      )
      return true
    }
    return super.application(app, open: url, options: options)
  }

  private let surfaceStore = NativeSurfaceStore()
}

#if canImport(Vision)
private extension CGImagePropertyOrientation {
  init(_ uiOrientation: UIImage.Orientation) {
    switch uiOrientation {
    case .up:
      self = .up
    case .upMirrored:
      self = .upMirrored
    case .down:
      self = .down
    case .downMirrored:
      self = .downMirrored
    case .left:
      self = .left
    case .leftMirrored:
      self = .leftMirrored
    case .right:
      self = .right
    case .rightMirrored:
      self = .rightMirrored
    @unknown default:
      self = .up
    }
  }
}
#endif

final class ImageSaver: NSObject {
  static let shared = ImageSaver()
  private var pendingResult: FlutterResult?

  func save(image: UIImage, result: @escaping FlutterResult) {
    pendingResult = result
    UIImageWriteToSavedPhotosAlbum(
      image,
      self,
      #selector(saveCompleted(_:didFinishSavingWithError:contextInfo:)),
      nil
    )
  }

  @objc
  private func saveCompleted(
    _ image: UIImage,
    didFinishSavingWithError error: Error?,
    contextInfo: UnsafeRawPointer?
  ) {
    if let error {
      pendingResult?(
        FlutterError(
          code: "save_failed",
          message: error.localizedDescription,
          details: nil
        )
      )
    } else {
      pendingResult?("Overlay uložen do fotek.")
    }
    pendingResult = nil
  }
}

final class NativeSurfaceStore {
  private let appGroupId = RunCyraSharedConstants.appGroupId
  private let payloadKey = RunCyraSharedConstants.surfacePayloadKey
  private let exportedAtKey = "widget_surface_exported_at_v1"
  private let surfaceCountKey = "widget_surface_count_v1"

  func export(payload: [String: Any]) -> [String: Any] {
    let defaults = storageDefaults()
    defaults.set(payload, forKey: payloadKey)
    defaults.set(isoTimestamp(), forKey: exportedAtKey)
    defaults.set(payload["surfaceCount"] as? Int ?? 0, forKey: surfaceCountKey)

    #if canImport(WidgetKit)
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
    #endif

    return readStatus()
  }

  func clearPayload() {
    let defaults = storageDefaults()
    defaults.removeObject(forKey: payloadKey)
    defaults.removeObject(forKey: exportedAtKey)
    defaults.removeObject(forKey: surfaceCountKey)

    let unityKeys = [
      "unity_world_state_json",
      "runcyra_trophy_room_state_v1",
      "runcyra_field_tutorial_done",
      "runcyra_tutorial_complete",
      "runcyra_ghost_offset"
    ]
    let standard = UserDefaults.standard
    for key in unityKeys {
      standard.removeObject(forKey: key)
    }

    #if canImport(WidgetKit)
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
    #endif
  }

  func readStatus() -> [String: Any] {
    let defaults = storageDefaults()
    let storageMode = defaults === UserDefaults.standard ? "standard_defaults" : "app_group"
    let exportedAt = defaults.string(forKey: exportedAtKey) ?? ""
    let surfaceCount = defaults.integer(forKey: surfaceCountKey)
    let hasPayload = defaults.dictionary(forKey: payloadKey) != nil

    let summary: String
    if hasPayload {
      let storageLabel = storageMode == "app_group" ? "App Group" : "lokální úložiště"
      summary =
        "Data pro nativní widgety jsou připravena (\(surfaceCount) ploch, \(storageLabel))."
    } else {
      summary =
        "Zatím nebyla exportována žádná data pro widgety. Spusť export ve Widget Studiu nebo ulož trénink."
    }

    return [
      "isAvailable": true,
      "storageMode": storageMode,
      "lastExportedAt": exportedAt,
      "exportedSurfaceCount": surfaceCount,
      "summary": summary
    ]
  }

  private func storageDefaults() -> UserDefaults {
    UserDefaults(suiteName: appGroupId) ?? UserDefaults.standard
  }

  private func isoTimestamp() -> String {
    ISO8601DateFormatter().string(from: Date())
  }
}

#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.1, *)
final class RunningLiveActivityManager {
  static let shared = RunningLiveActivityManager()
  private var currentActivity: Activity<RunningActivityAttributes>?

  func setup(channel: FlutterMethodChannel) {
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "unavailable", message: "Manager is unavailable", details: nil))
        return
      }
      self.handle(call: call, result: result)
    }
  }

  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isSupported":
      result(ActivityAuthorizationInfo().areActivitiesEnabled)

    case "startRunningActivity":
      guard let args = call.arguments as? [String: Any] else {
        result(FlutterError(code: "invalid_args", message: "Missing arguments", details: nil))
        return
      }
      startActivity(args: args, result: result)

    case "updateRunningActivity":
      guard let args = call.arguments as? [String: Any] else {
        result(FlutterError(code: "invalid_args", message: "Missing arguments", details: nil))
        return
      }
      updateActivity(args: args, result: result)

    case "stopRunningActivity":
      guard let args = call.arguments as? [String: Any] else {
        stopActivity(policy: "default", finalState: nil, result: result)
        return
      }
      let policy = args["dismissalPolicy"] as? String ?? "default"
      stopActivity(policy: policy, finalState: args, result: result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startActivity(args: [String: Any], result: @escaping FlutterResult) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else {
      result(FlutterError(code: "disabled", message: "Live Activities are disabled by user or system", details: nil))
      return
    }

    let activityType = args["activityType"] as? String ?? "Běh"
    let athleteName = args["athleteName"] as? String ?? "RunCyra Runner"
    let distanceKm = args["distanceKm"] as? Double ?? 0.0
    let pace = args["pace"] as? String ?? "--:--"
    let heartRateZone = args["heartRateZone"] as? Int ?? 1
    let heartRate = args["heartRate"] as? Int ?? 0
    let isPaused = args["isPaused"] as? Bool ?? false
    let startTimeMs = args["startTimeEpochMs"] as? Int64 ?? Int64(Date().timeIntervalSince1970 * 1000)
    let startTime = Date(timeIntervalSince1970: Double(startTimeMs) / 1000.0)

    let targetPaceSeconds = args["targetPaceSeconds"] as? Double
    var targetPaceStr: String?
    if let targetPaceSeconds = targetPaceSeconds, targetPaceSeconds > 0 {
      let min = Int(targetPaceSeconds) / 60
      let sec = Int(targetPaceSeconds) % 60
      targetPaceStr = String(format: "%d:%02d", min, sec)
    }

    let currentIntervalLabel = (args["currentIntervalLabel"] as? String).flatMap {
      $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0
    }
    let latestCheer = (args["latestCheer"] as? String).flatMap {
      $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0
    }

    let attributes = RunningActivityAttributes(
      activityType: activityType,
      athleteName: athleteName,
      startTime: startTime
    )

    let contentState = RunningActivityAttributes.ContentState(
      distanceKm: distanceKm,
      pace: pace,
      heartRateZone: heartRateZone,
      heartRate: heartRate,
      formattedDuration: "00:00",
      isPaused: isPaused,
      targetPace: targetPaceStr,
      currentIntervalLabel: currentIntervalLabel,
      latestCheer: latestCheer
    )

    do {
      if #available(iOS 16.2, *) {
        let content = ActivityContent(
          state: contentState,
          staleDate: Date().addingTimeInterval(300),
          relevanceScore: 100
        )
        let activity = try Activity.request(
          attributes: attributes,
          content: content,
          pushType: nil
        )
        self.currentActivity = activity
        result([
          "success": true,
          "activityId": activity.id
        ])
      } else {
        let activity = try Activity.request(
          attributes: attributes,
          contentState: contentState,
          pushType: nil
        )
        self.currentActivity = activity
        result([
          "success": true,
          "activityId": activity.id
        ])
      }
    } catch {
      result(FlutterError(code: "request_failed", message: error.localizedDescription, details: nil))
    }
  }

  private func updateActivity(args: [String: Any], result: @escaping FlutterResult) {
    var targetActivity = self.currentActivity
    if targetActivity == nil {
      if let existing = Activity<RunningActivityAttributes>.activities.first {
        targetActivity = existing
        self.currentActivity = existing
      } else {
        result(false)
        return
      }
    }

    guard let activity = targetActivity else {
      result(false)
      return
    }

    let distanceKm = args["distanceKm"] as? Double ?? 0.0
    let pace = args["pace"] as? String ?? "--:--"
    let heartRateZone = args["heartRateZone"] as? Int ?? 1
    let heartRate = args["heartRate"] as? Int ?? 0
    let formattedDuration = args["formattedDuration"] as? String ?? "00:00"
    let isPaused = args["isPaused"] as? Bool ?? false

    let targetPaceSeconds = args["targetPaceSeconds"] as? Double
    var targetPaceStr: String?
    if let targetPaceSeconds = targetPaceSeconds, targetPaceSeconds > 0 {
      let min = Int(targetPaceSeconds) / 60
      let sec = Int(targetPaceSeconds) % 60
      targetPaceStr = String(format: "%d:%02d", min, sec)
    }

    let currentIntervalLabel = (args["currentIntervalLabel"] as? String).flatMap {
      $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0
    }
    let latestCheer = (args["latestCheer"] as? String).flatMap {
      $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0
    }

    let updatedState = RunningActivityAttributes.ContentState(
      distanceKm: distanceKm,
      pace: pace,
      heartRateZone: heartRateZone,
      heartRate: heartRate,
      formattedDuration: formattedDuration,
      isPaused: isPaused,
      targetPace: targetPaceStr,
      currentIntervalLabel: currentIntervalLabel,
      latestCheer: latestCheer
    )

    Task {
      if #available(iOS 16.2, *) {
        let content = ActivityContent(
          state: updatedState,
          staleDate: Date().addingTimeInterval(300),
          relevanceScore: isPaused ? 50 : 100
        )
        await activity.update(content)
      } else {
        await activity.update(using: updatedState)
      }
      DispatchQueue.main.async {
        result(true)
      }
    }
  }

  private func stopActivity(policy: String, finalState: [String: Any]?, result: @escaping FlutterResult) {
    let dismissalPolicy: ActivityUIDismissalPolicy = policy == "immediate" ? .immediate : .default

    guard let activity = self.currentActivity ?? Activity<RunningActivityAttributes>.activities.first else {
      self.currentActivity = nil
      result(true)
      return
    }

    let distanceKm = finalState?["finalDistanceKm"] as? Double ?? 0.0
    let pace = finalState?["finalAveragePace"] as? String ?? "--:--"
    let duration = finalState?["finalDuration"] as? String ?? "00:00"

    let endState = RunningActivityAttributes.ContentState(
      distanceKm: distanceKm,
      pace: pace,
      heartRateZone: 1,
      heartRate: 0,
      formattedDuration: duration,
      isPaused: true,
      targetPace: nil
    )

    Task {
      if #available(iOS 16.2, *) {
        let content = ActivityContent(
          state: endState,
          staleDate: nil,
          relevanceScore: 0
        )
        await activity.end(content, dismissalPolicy: dismissalPolicy)
      } else {
        await activity.end(using: endState, dismissalPolicy: dismissalPolicy)
      }
      DispatchQueue.main.async {
        self.currentActivity = nil
        result(true)
      }
    }
  }
}
#endif

// MARK: - App Intents & Siri / Action Button Bridge

final class AppIntentActionBridge {
  static let shared = AppIntentActionBridge()

  private var channel: FlutterMethodChannel?

  private init() {}

  func attach(channel: FlutterMethodChannel) {
    self.channel = channel
    RunCyraPendingIntentStore.shared.onDispatch = { [weak self] payload in
      self?.sendToChannel(payload)
    }
    flushPendingToChannel()
  }

  func dispatch(action: String, sport: String?) {
    RunCyraPendingIntentStore.shared.save(action: action, sport: sport)
  }

  func flushPendingToChannel() {
    guard let payload = RunCyraPendingIntentStore.shared.peek() else { return }
    sendToChannel(payload)
  }

  func consumePendingAction() -> [String: String]? {
    RunCyraPendingIntentStore.shared.consume()
  }

  private func sendToChannel(_ payload: [String: String]) {
    guard let channel else { return }
    DispatchQueue.main.async {
      channel.invokeMethod("onAppIntentAction", arguments: payload) { response in
        if !(response is FlutterError),
          !((response as? NSObject) === FlutterMethodNotImplemented) {
          RunCyraPendingIntentStore.shared.clear()
        }
      }
    }
  }
}
