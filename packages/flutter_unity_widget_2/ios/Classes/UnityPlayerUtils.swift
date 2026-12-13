//
//  UnityPlayerUtils.swift
//  flutter_unity_widget
//
//  Created by Rex Raphael on 30/01/2021.
//

import Foundation
import MachO
import UIKit
#if !targetEnvironment(simulator)
import UnityFramework
#endif

private var unity_warmed_up = false
// Hack to work around iOS SDK 4.3 linker problem
// we need at least one __TEXT, __const section entry in main application .o files
// to get this section emitted at right time and so avoid LC_ENCRYPTION_INFO size miscalculation
private let constsection = 0

// keep arg for unity init from non main
var gArgc: Int32 = 0
var gArgv: UnsafeMutablePointer<UnsafeMutablePointer<Int8>?>? = nil
var appLaunchOpts: [UIApplication.LaunchOptionsKey: Any]? = [:]

private func UnityPluginLog(_ message: String) {
    NSLog("[AthleticsUnity] %@", message)
}

/***********************************PLUGIN_ENTRY STARTS**************************************/
public func InitUnityIntegration(argc: Int32, argv: UnsafeMutablePointer<UnsafeMutablePointer<Int8>?>?) {
    gArgc = argc
    gArgv = argv
}

public func InitUnityIntegrationWithOptions(
    argc: Int32,
    argv: UnsafeMutablePointer<UnsafeMutablePointer<Int8>?>?,
    _ launchingOptions:  [UIApplication.LaunchOptionsKey: Any]?) {
    gArgc = argc
    gArgv = argv
    appLaunchOpts = launchingOptions
}
/***********************************PLUGIN_ENTRY END**************************************/

#if !targetEnvironment(simulator)
// Load unity framework for first run
func UnityFrameworkLoad() -> UnityFramework? {
    let bundlePath = Bundle.main.bundlePath + "/Frameworks/UnityFramework.framework"

    guard let bundle = Bundle(path: bundlePath) else {
        UnityPluginLog("UnityFramework bundle missing at \(bundlePath)")
        return nil
    }

    if !bundle.isLoaded {
        guard bundle.load() else {
            UnityPluginLog("UnityFramework bundle failed to load at \(bundlePath)")
            return nil
        }
    }

    guard let framework = bundle.principalClass?.getInstance() else {
        UnityPluginLog("UnityFramework principal class did not return an instance")
        return nil
    }

    if framework.appController() == nil {
        if let executeHeader = _dyld_get_image_header(0) {
            executeHeader.withMemoryRebound(to: mach_header_64.self, capacity: 1) { header in
                framework.setExecuteHeader(header)
            }
        } else {
            UnityPluginLog("Unable to resolve main executable Mach-O header")
        }
    }

    return framework
}
#endif

/*********************************** GLOBAL FUNCS & VARS START**************************************/
public var globalControllers: Array<FLTUnityWidgetController> = [FLTUnityWidgetController]()

private var unityPlayerUtils: UnityPlayerUtils? = nil
func GetUnityPlayerUtils() -> UnityPlayerUtils {

    if unityPlayerUtils == nil {
        unityPlayerUtils = UnityPlayerUtils()
    }

    return unityPlayerUtils ?? UnityPlayerUtils()
}

/*********************************** GLOBAL FUNCS & VARS END****************************************/

#if !targetEnvironment(simulator)
var controller: UnityAppController?
var sharedApplication: UIApplication?

@objc protocol UnityEventListener: AnyObject {

    func onReceiveMessage(_ message: UnsafePointer<Int8>?)

}

@objc public class UnityPlayerUtils: UIResponder, UIApplicationDelegate, UnityFrameworkListener {
    var ufw: UnityFramework!
    private var _isUnityPaused = false
    private var _isUnityReady = false
    private var _isUnityLoaded = false
    private var callbacksRegistered = false
    private var appStateObserversRegistered = false
    private var unityReadyObserver: NSObjectProtocol?

    @discardableResult
    func initUnity() -> Bool {
        if (self.unityIsInitiallized()) {
            self.ufw?.showUnityWindow()
            return true
        }

        registerUnityCallbacks()

        guard let framework = UnityFrameworkLoad() else {
            self._isUnityReady = false
            self._isUnityLoaded = false
            return false
        }

        self.ufw = framework

        if Bundle.main.path(forResource: "globalgamemanagers", ofType: nil, inDirectory: "Data") == nil {
            UnityPluginLog("Unity Data/globalgamemanagers is missing from the main app bundle")
        }

        // Unity's generated iOS export places Data in the main app bundle by default.
        // Passing nil keeps Unity from looking inside UnityFramework.framework/Data.
        self.ufw?.setDataBundleId(nil)

        registerUnityListener()
        self.ufw?.runEmbedded(withArgc: gArgc, argv: gArgv, appLaunchOpts: appLaunchOpts)

        if self.ufw?.appController() != nil {
            controller = self.ufw?.appController()
            self.ufw?.appController()?.window?.windowLevel = UIWindow.Level(UIWindow.Level.normal.rawValue - 1)
        }
        _isUnityLoaded = true
        return true
    }

    private func registerUnityCallbacks() {
        if callbacksRegistered {
            return
        }

        callbacksRegistered = true

        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("UnityOnMessage"),
            object: nil,
            queue: OperationQueue.main
        ) { notification in
            let message = notification.userInfo?["message"] as? String ?? ""
            for c in globalControllers {
                c.handleMessage(message: message)
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("UnityOnSceneLoaded"),
            object: nil,
            queue: OperationQueue.main
        ) { notification in
            guard let userInfo = notification.userInfo else {
                return
            }

            let buildIndex = userInfo["buildIndex"] as? Int ?? 0
            let isLoaded = userInfo["isLoaded"] as? Bool ?? false
            let isValid = userInfo["isValid"] as? Bool ?? false
            let sceneName = userInfo["name"] as? String ?? ""

            let info: Dictionary<String, Any> = [
                "name": sceneName,
                "buildIndex": buildIndex,
                "isLoaded": isLoaded,
                "isValid": isValid,
            ]

            for c in globalControllers {
                c.handleSceneChangeEvent(info: info)
            }
        }
    }

    // check if unity is initiallized
    func unityIsInitiallized() -> Bool {
        if self.ufw != nil {
            return true
        }

        return false
    }

    // Create new unity player
    func createPlayer(completed: @escaping (_ view: UIView?) -> Void) {
        if self.unityIsInitiallized() && self._isUnityReady {
            completed(controller?.rootView)
            return
        }

        if unityReadyObserver != nil {
            NotificationCenter.default.removeObserver(unityReadyObserver!)
            unityReadyObserver = nil
        }

        unityReadyObserver = NotificationCenter.default.addObserver(forName: NSNotification.Name("UnityReady"), object: nil, queue: OperationQueue.main, using: { note in
            self._isUnityReady = true
            completed(controller?.rootView)
            if let observer = self.unityReadyObserver {
                NotificationCenter.default.removeObserver(observer)
                self.unityReadyObserver = nil
            }
        })

        DispatchQueue.main.async {
//            if (sharedApplication == nil) {
//                sharedApplication = UIApplication.shared
//            }

            // Always keep Flutter window on top
//            let flutterUIWindow = sharedApplication?.keyWindow
//            flutterUIWindow?.windowLevel = UIWindow.Level(UIWindow.Level.normal.rawValue + 1) // Always keep Flutter window in top
//            sharedApplication?.keyWindow?.windowLevel = UIWindow.Level(UIWindow.Level.normal.rawValue + 1)

            guard self.initUnity() else {
                completed(nil)
                return
            }

            unity_warmed_up = true
            self._isUnityReady = controller?.rootView != nil
            self._isUnityLoaded = true

            self.listenAppState()

            completed(controller?.rootView)
        }

    }

    func registerUnityListener() {
        if self.unityIsInitiallized() {
            self.ufw?.register(self)
        }
    }

    func unregisterUnityListener() {
        if self.unityIsInitiallized() {
            self.ufw?.unregisterFrameworkListener(self)
        }
    }

    @objc
    public func unityDidUnload(_ notification: Notification!) {
        unregisterUnityListener()
        self.ufw = nil
        self._isUnityReady = false
        self._isUnityLoaded = false
    }

    @objc func handleAppStateDidChange(notification: Notification?) {
        if !self._isUnityReady {
            return
        }

        let unityAppController = self.ufw?.appController() as? UnityAppController
        let application = UIApplication.shared

        if notification?.name == UIApplication.willResignActiveNotification {
            unityAppController?.applicationWillResignActive(application)
        } else if notification?.name == UIApplication.didEnterBackgroundNotification {
            unityAppController?.applicationDidEnterBackground(application)
        } else if notification?.name == UIApplication.willEnterForegroundNotification {
            unityAppController?.applicationWillEnterForeground(application)
        } else if notification?.name == UIApplication.didBecomeActiveNotification {
            unityAppController?.applicationDidBecomeActive(application)
        } else if notification?.name == UIApplication.willTerminateNotification {
            return
        } else if notification?.name == UIApplication.didReceiveMemoryWarningNotification {
            unityAppController?.applicationDidReceiveMemoryWarning(application)
        }
    }


    // Listener for app lifecycle eventa
    func listenAppState() {
        if appStateObserversRegistered {
            return
        }
        appStateObserversRegistered = true

        for name in [
            UIApplication.didBecomeActiveNotification,
            UIApplication.didEnterBackgroundNotification,
            UIApplication.willTerminateNotification,
            UIApplication.willResignActiveNotification,
            UIApplication.willEnterForegroundNotification,
            UIApplication.didReceiveMemoryWarningNotification
        ] {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(self.handleAppStateDidChange),
                name: name,
                object: nil)
        }
    }
    // Pause unity player
    func pause() {
        self.ufw?.pause(true)
        self._isUnityPaused = true
    }

    // Resume unity player
    func resume() {
        self.ufw?.pause(false)
        self._isUnityPaused = false
    }

    // Unoad unity player
    func unload() {
        self.ufw?.unloadApplication()
        self._isUnityPaused = true
        self._isUnityLoaded = false
    }

    func isUnityLoaded() -> Bool {
        return _isUnityLoaded
    }

    func isUnityPaused() -> Bool {
        return _isUnityPaused
    }

    // Quit unity player application
    func quit() {
        self.ufw?.quitApplication(0)
        self._isUnityLoaded = false
    }

    // Post message to unity
    func postMessageToUnity(gameObject: String?, unityMethodName: String?, unityMessage: String?) {
        if self.unityIsInitiallized() {
            self.ufw?.sendMessageToGO(withName: gameObject, functionName: unityMethodName, message: unityMessage)
        }
    }

    /// Handle incoming unity messages looping through all controllers and passing payload to
    /// the controller handler methods
    @objc
    func unityMessageHandlers(_ message: UnsafePointer<Int8>?) {
        for c in globalControllers {
            if let strMsg = message {
                c.handleMessage(message: String(utf8String: strMsg) ?? "")
            } else {
                c.handleMessage(message: "")
            }
        }
    }

    func unitySceneLoadedHandlers(name: UnsafePointer<Int8>?, buildIndex: UnsafePointer<Int32>?, isLoaded: UnsafePointer<Bool>?, isValid: UnsafePointer<Bool>?) {
        if let sceneName = name,
           let bIndex = buildIndex,
           let loaded = isLoaded,
           let valid = isValid {

            let loadedVal = Bool((Int(bitPattern: loaded) != 0))
            let validVal = Bool((Int(bitPattern: valid) != 0))

            let addObject: Dictionary<String, Any> = [
                "name": String(utf8String: sceneName) ?? "",
                "buildIndex": Int(bitPattern: bIndex),
                "isLoaded": loadedVal,
                "isValid": validVal,
            ]

            for c in globalControllers {
                c.handleSceneChangeEvent(info: addObject)
            }
        }
    }
}
#else
@objc public class UnityPlayerUtils: NSObject {
    func createPlayer(completed: @escaping (_ view: UIView?) -> Void) {
        completed(nil)
    }

    func postMessageToUnity(gameObject: String?, unityMethodName: String?, unityMessage: String?) {}

    func pause() {}

    func resume() {}

    func unload() {}

    func quit() {}

    func isUnityLoaded() -> Bool { false }

    func isUnityPaused() -> Bool { true }

    func unityIsInitiallized() -> Bool { false }
}
#endif
