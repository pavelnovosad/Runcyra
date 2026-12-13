import SwiftUI
#if canImport(WidgetKit) && canImport(AppIntents)
import WidgetKit
import AppIntents

@available(iOS 18.0, *)
public struct RunCyraQuickRunControlWidget: ControlWidget {
  public init() {}

  public var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(
      kind: "com.athletics.athleticsApp.RunCyraWidgets.QuickRunControl"
    ) {
      ControlWidgetButton(action: StartRunCyraActivityIntent()) {
        Label("Spustit běh", systemImage: "figure.run")
      }
    }
    .displayName("RUNCYRA Rychlý běh")
    .description("Spustí záznam běhu v RUNCYRA jedním klepnutím z Ovládacího centra.")
  }
}
#endif
