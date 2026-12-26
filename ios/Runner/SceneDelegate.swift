import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    handleIncomingUrlContexts(connectionOptions.urlContexts)
  }

  override func scene(
    _ scene: UIScene,
    openURLContexts URLContexts: Set<UIOpenURLContext>
  ) {
    super.scene(scene, openURLContexts: URLContexts)
    handleIncomingUrlContexts(URLContexts)
  }

  override func sceneWillResignActive(_ scene: UIScene) {
    super.sceneWillResignActive(scene)
    let keyWindow = (scene as? UIWindowScene)?.windows.first(where: \.isKeyWindow) ?? window
    PrivacySnapshotGuard.show(in: keyWindow)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    PrivacySnapshotGuard.hide()
  }

  private func handleIncomingUrlContexts(_ contexts: Set<UIOpenURLContext>) {
    for context in contexts {
      let url = context.url
      if url.scheme == "runcyra" && url.host == "run" {
        AppIntentActionBridge.shared.dispatch(
          action: "start_recording",
          sport: "running"
        )
        break
      }
    }
  }
}
