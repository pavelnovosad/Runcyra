# App Store Preflight & Privacy Manifest Audit

Audit připravenosti iOS projektu před nahráním do TestFlightu / App Store Review.

## 1. Privacy Manifesty (`PrivacyInfo.xcprivacy`)
| Target | Soubor | Stav | Ověřeno |
|---|---|---|---|
| `Runner` | `ios/Runner/PrivacyInfo.xcprivacy` | PASS | Deklarovány `UserDefaults` (`CA92.1`, `1C8F.1`), `FileTimestamp` (`C617.1`), `SystemBootTime` (`35F9.1`), `DiskSpace` (`E174.1`), `NSPrivacyTracking = true` (kvůli AdMob / ATT) a typy sbíraných dat (`Health`, `Fitness`, `PreciseLocation`, `DeviceID`, `CrashData`, `PurchaseHistory`). |
| `RunCyraWidgets` | `ios/RunCyraWidgets/PrivacyInfo.xcprivacy` | PASS | `NSPrivacyTracking = false`, `UserDefaults` (`1C8F.1`, `CA92.1`). |
| `RunCyraWatch` | `ios/RunCyraWatch/PrivacyInfo.xcprivacy` | PASS | `NSPrivacyTracking = false`, `UserDefaults` (`1C8F.1`, `CA92.1`). |
| `RunCyraWatchWidgets` | `ios/RunCyraWatchWidgets/PrivacyInfo.xcprivacy` | PASS | `NSPrivacyTracking = false`, `UserDefaults` (`CA92.1`, `1C8F.1`). |

## 2. `Info.plist` & Oprávnění (`ios/Runner/Info.plist`)
- **Lokalizace**: `en`, `cs`, `de`, `es` deklarovány v `CFBundleLocalizations`.
- **Background Modes**: `fetch`, `processing`, `location`, `audio` (každý odůvodněn GPS záznamem a hlasovým audio koučem).
- **Usage Descriptions**: Vyplněny jasné účely pro Camera, PhotoLibrary (+Add), Location (WhenInUse + Always), Motion, Bluetooth, HealthShare/HealthUpdate, Microphone, SpeechRecognition, FaceID a App Tracking Transparency (`NSUserTrackingUsageDescription`).
- **Export Compliance**: `ITSAppUsesNonExemptEncryption = false`.

## 3. App Groups & Entitlements (OPRAVENO)
- Zjištěn nesoulad App Group ID:
  - `Runner.entitlements`, `RunCyraWidgetsExtension.entitlements` a `RunCyraWatchApp.entitlements` používaly `group.runcyra.surfaces`.
  - `WatchSessionController.swift`, `RunCyraWatchComplications.swift` a `RunCyraWatchWidgets.entitlements` však používaly staré ID `group.com.athletics.athleticsApp`, takže hodinky a komplikace nemohly sdílet snapshot.
  - **Oprava**: Sjednoceno na `group.runcyra.surfaces` napříč všemi targety.

## 4. Blokery před odesláním do App Store Connect (vyžaduje placený Apple Developer Team)
- **Sign in with Apple (`ios/Runner/Runner.entitlements`)**: Aktuálně je klíč `com.apple.developer.applesignin` zakomentován pro lokální podpis Personal Teamem (`8R3H3UVGRP`). Protože aplikace používá `sign_in_with_apple` a má přihlášení přes Google, je před produkčním archivem nutné tento klíč v `Runner.entitlements` odkomentovat (vyžaduje placený Apple Developer účet, jinak App Store Review aplikaci zamítne podle Guideline 4.8).
- **HealthKit & App Groups Provisioning**: V Apple Developer Portal musí mít App ID pro `Runner`, `RunCyraWidgets`, `RunCyraWatch` a `RunCyraWatchWidgets` povolenou skupinu `group.runcyra.surfaces`.
- **AdMob / ATT**: Ověřit, že produkční build zobrazuje ATT dialog před inicializací personalizovaných reklam (`NSPrivacyTracking = true`).
