import Foundation

#if canImport(AppIntents)
import AppIntents

@available(iOS 16.0, *)
public enum RunCyraSportIntentOption: String, AppEnum, Sendable {
  case running
  case trailRunning
  case cycling
  case walking

  public static var typeDisplayRepresentation: TypeDisplayRepresentation = "Aktivita"

  public static var caseDisplayRepresentations: [RunCyraSportIntentOption: DisplayRepresentation] = [
    .running: "Běh",
    .trailRunning: "Trailový běh",
    .cycling: "Cyklistika",
    .walking: "Chůze",
  ]
}

@available(iOS 16.0, *)
public struct StartRunCyraActivityIntent: AppIntent {
  public static var title: LocalizedStringResource = "Spustit běh"
  public static var description = IntentDescription("Otevře záznam aktivity v RUNCYRA.")
  public static var openAppWhenRun: Bool = true

  @Parameter(title: "Aktivita", default: .running)
  public var sport: RunCyraSportIntentOption

  public init() {
    self.sport = .running
  }

  public init(sport: RunCyraSportIntentOption = .running) {
    self.sport = sport
  }

  public static var parameterSummary: some ParameterSummary {
    Summary("Spustit \(\.$sport) v RUNCYRA")
  }

  public func perform() async throws -> some IntentResult {
    let selectedSport = sport.rawValue
    await MainActor.run {
      RunCyraPendingIntentStore.shared.save(
        action: "start_recording",
        sport: selectedSport
      )
    }
    return .result()
  }
}

@available(iOS 16.0, *)
public struct OpenRunCyraTodayIntent: AppIntent {
  public static var title: LocalizedStringResource = "Otevřít přehled Dnes"
  public static var description = IntentDescription("Zobrazí denní připravenost a zátěž v RUNCYRA.")
  public static var openAppWhenRun: Bool = true

  public init() {}

  public func perform() async throws -> some IntentResult {
    await MainActor.run {
      RunCyraPendingIntentStore.shared.save(
        action: "open_today",
        sport: nil
      )
    }
    return .result()
  }
}

@available(iOS 16.0, *)
public struct RunCyraAppShortcuts: AppShortcutsProvider {
  public static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: StartRunCyraActivityIntent(),
      phrases: [
        "Spusť běh v \(.applicationName)",
        "Začni trénink v \(.applicationName)",
        "Start a run in \(.applicationName)",
      ],
      shortTitle: "Spustit běh",
      systemImageName: "figure.run"
    )
    AppShortcut(
      intent: OpenRunCyraTodayIntent(),
      phrases: [
        "Otevři přehled v \(.applicationName)",
        "Show today readiness in \(.applicationName)",
      ],
      shortTitle: "Přehled Dnes",
      systemImageName: "heart.text.square"
    )
  }
}
#endif
