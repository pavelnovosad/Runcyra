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
