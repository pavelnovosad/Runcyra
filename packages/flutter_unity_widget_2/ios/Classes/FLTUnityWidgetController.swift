//
//  FLTUnityViewController.swift
//  flutter_unity_widget
//
//  Created by Rex Raphael on 30/01/2021.
//

import Foundation
import UIKit
#if !targetEnvironment(simulator)
import UnityFramework
#endif

// Defines unity controllable from Flutter.
public class FLTUnityWidgetController: NSObject, FLTUnityOptionsSink, FlutterPlatformView {
    private var _rootView: FLTUnityView
    private var viewId: Int64 = 0
    private var channel: FlutterMethodChannel?
    private weak var registrar: (NSObjectProtocol & FlutterPluginRegistrar)?
    
    private var _disposed = false
    private var runImmediately = false
    private var unloadOnDispose = false

    init(
        frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?,
        registrar: NSObjectProtocol & FlutterPluginRegistrar
    ) {
        self._rootView = FLTUnityView(frame: frame)
        super.init()

        globalControllers.append(self)

        self.viewId = viewId
        if let params = args as? [String: Any] {
            if let shouldUnload = params["unloadOnDispose"] as? Bool {
                self.unloadOnDispose = shouldUnload
            }
            if let shouldRunImmediately = params["runImmediately"] as? Bool {
                self.runImmediately = shouldRunImmediately
            }
        }

        let channelName = String(format: "plugin.xraph.com/unity_view_%lld", viewId)
        self.channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())

        self.channel?.setMethodCallHandler(self.methodHandler)
        self.attachView()
    }

    func methodHandler(_ call: FlutterMethodCall, result: FlutterResult) {
        if call.method == "unity#dispose" {
            self.dispose()
            result(nil)
        } else {
            self.reattachView()
            if call.method == "unity#isReady" {
                result(GetUnityPlayerUtils().unityIsInitiallized())
            } else if call.method == "unity#isLoaded" {
                let _isUnloaded = GetUnityPlayerUtils().isUnityLoaded()
                result(_isUnloaded)
            } else if call.method == "unity#createUnityPlayer" || call.method == "unity#createPlayer" {
                startUnityIfNeeded()
                result(true)
            } else if call.method == "unity#isPaused" {
                let _isPaused = GetUnityPlayerUtils().isUnityPaused()
                result(_isPaused)
            } else if call.method == "unity#pausePlayer" {
                GetUnityPlayerUtils().pause()
                result(nil)
            } else if call.method == "unity#postMessage" {
                self.postMessage(call: call, result: result)
            } else if call.method == "unity#resumePlayer" {
                GetUnityPlayerUtils().resume()
                result(nil)
            } else if call.method == "unity#unloadPlayer" {
                GetUnityPlayerUtils().unload()
                result(nil)
            } else if call.method == "unity#quitPlayer" {
                GetUnityPlayerUtils().quit()
                result(nil)
            } else if call.method == "unity#waitForUnity" {
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func setDisabledUnload(enabled: Bool) {
        unloadOnDispose = !enabled
    }

    public func view() -> UIView {
        return _rootView;
    }

    private func startUnityIfNeeded() {
        GetUnityPlayerUtils().createPlayer(completed: { [weak self] (view: UIView?) in
            guard let self = self, !self._disposed else {
                return
            }
            self.attachUnityRootViewIfAvailable()
        })
    }

    func attachView() {
        if runImmediately || GetUnityPlayerUtils().unityIsInitiallized() {
            startUnityIfNeeded()
        } else {
            attachUnityRootViewIfAvailable()
        }
    }

    private func attachUnityRootViewIfAvailable() {
        #if !targetEnvironment(simulator)
        guard let unityView = GetUnityPlayerUtils().ufw?.appController()?.rootView else {
            return
        }

        if let superview = unityView.superview, superview != _rootView {
            unityView.removeFromSuperview()
            superview.layoutIfNeeded()
        }

        if unityView.superview != _rootView {
            unityView.frame = _rootView.bounds
            unityView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            _rootView.addSubview(unityView)
            _rootView.setNeedsLayout()
            _rootView.layoutIfNeeded()
            self.channel?.invokeMethod("events#onViewReattached", arguments: "")
        } else {
            unityView.frame = _rootView.bounds
        }
        GetUnityPlayerUtils().resume()
        #endif
    }

    func reattachView() {
        #if !targetEnvironment(simulator)
        let unityView = GetUnityPlayerUtils().ufw?.appController()?.rootView
        let superview = unityView?.superview
        if superview != _rootView {
            attachView()
        }

        GetUnityPlayerUtils().resume()
        #endif
    }

    func removeViewIfNeeded() {
        #if !targetEnvironment(simulator)
        if GetUnityPlayerUtils().ufw == nil {
            return
        }

        let unityView = GetUnityPlayerUtils().ufw?.appController()?.rootView
        if _rootView == unityView?.superview {
            unityView?.removeFromSuperview()
            if globalControllers.isEmpty {
                _rootView.layoutIfNeeded()
                if unloadOnDispose {
                    GetUnityPlayerUtils().unload()
                } else {
                    GetUnityPlayerUtils().pause()
                }
            } else {
                globalControllers.last?.reattachView()
            }
            return
        }

        if globalControllers.isEmpty {
            if unloadOnDispose {
                GetUnityPlayerUtils().unload()
            } else {
                GetUnityPlayerUtils().pause()
            }
        }
        #endif
    }

    func dispose() {
        if _disposed {
            return
        }

        globalControllers.removeAll{ value in
            return value == self
        }

        channel?.setMethodCallHandler(nil)
        removeViewIfNeeded()
        
        _disposed = true
    }
    
    /// Handles messages from unity in the current view
    func handleMessage(message: String) {
        self.channel?.invokeMethod("events#onUnityMessage", arguments: message)
    }
    
    
    /// Handles scene changed event from unity in the current view
    func handleSceneChangeEvent(info: Dictionary<String, Any>) {
        self.channel?.invokeMethod("events#onUnitySceneLoaded", arguments: info)
    }
    
    /// Post messages to unity from flutter
    func postMessage(call: FlutterMethodCall, result: FlutterResult) {
        guard let args = call.arguments else {
            result("iOS could not recognize flutter arguments in method: (postMessage)")
            return
        }

        if let myArgs = args as? [String: Any],
           let gObj = myArgs["gameObject"] as? String,
           let method = myArgs["methodName"] as? String,
           let message = myArgs["message"] as? String {
            GetUnityPlayerUtils().postMessageToUnity(gameObject: gObj, unityMethodName: method, unityMessage: message)
            result(nil)
        } else {
            result(FlutterError(code: "-1", message: "iOS could not extract " +
                   "flutter arguments in method: (postMessage)", details: nil))
        }
    }
}
