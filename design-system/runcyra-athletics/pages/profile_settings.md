# Profile, Biometric Vault & System Settings Page Design Specification

> **Module:** Athlete Identity, Vault & Configuration (`lib/screens/profile/profile_screen.dart`, `settings_screen.dart`, `health_records_vault_screen.dart`, `data_privacy_screen.dart`, `terms_of_service_screen.dart`, `system_health_screen.dart`, `sensor_unlock_hub_screen.dart`)  
> **Accent Signature:** Obsidian Slate (`#0F172A`), Cool Silver (`#CBD5E1`) & Laser Cyan (`#39E9FF`)  
> **Standard:** Cyber-Athletics Luxury (Master Specification v3.0.0)

---

## 1. Purpose & Layout Architecture

The Profile and Settings center gives the athlete sovereign ownership of their athletic data, biometrics, hardware sensor bridges (Bluetooth chest straps, footpods, smart rings), offline backup archives, and privacy controls.

### Layout Wireframe & Stacking Order

```
[Screen Header: "ATHLETE PROFILE" + System Build Telemetry Chip]
     ↓ (20px gap)
[Athlete ID Identity Card: 3D Hologram Avatar + Olympic Class + XP Level + Club Tag]
     ↓ (20px gap)
[Mandatory Language Switcher: CyraSegmentedControl (🇺🇸 English (Default) | 🇨🇿 Čeština | 🇩🇪 Deutsch | 🇪🇸 Español)]
     ↓ (20px gap)
[Hardware Sensor Bridges: BLE Heart Rate, Stride Footpod, Smart Insole, GPS Watch]
     ↓ (24px gap)
[Biometric Vault Status: AES-256 Offline Storage Status + Last Sync Timestamp]
     ↓ (24px gap)
[Configuration Accordion Groups:
   • Sync Integrations (Strava, Garmin, Apple HealthKit)
   • Audio & Haptic Feedback Settings
   • Graphics & 3D Stadium Realism Level (M1/M2/M3 / Mobile Ultra)
   • Data Privacy & Sovereign Export]
     ↓ (24px gap)
[Legal & Version Footer: Build Hash, WADA Disclaimer, Terms of Service]
     ↓ (32px bottom buffer for NavDock)
```

---

## 2. Component Specifications

### 2.1 Athlete Identity Card
- **Container:** `CyraCard` at `CyraElevation.e2`, with frosted slate surface (`#070B19`) and subtle cyan rim border.
- **Avatar:** 72px squircle with specular rim and Olympic gold ring badge for verified athletes.
- **Key Stats Grid:** 3 mini-metrics: "VO2 Max", "Career Distance", "World Rank" rendered in `Barlow Condensed` 24px Bold.
- **Action:** `CyraButton` compact variant to edit biometrics (weight, height, resting HR, max HR).

### 2.2 Mandatory Language Switcher (`CyraSegmentedControl`)
- **Status:** Mandatory core UX control (English-First default with optional Czech, German, Spanish).
- **Styling:** Frosted glass segmented dock (`CyraSegmentedControl`) spanning full card width.
- **Active Segment:** Laser Cyan glow (`#39E9FF`) with 1px specular rim border and bold `#F8FAFC` label.
- **Options:** `🇺🇸 English (Default)`, `🇨🇿 Čeština`, `🇩🇪 Deutsch`, `🇪🇸 Español`.
- **Interactivity:** Instant reactive re-rendering of entire widget tree via `AppLocaleController.instance.setLocaleCode(code)` + `HapticFeedback.selectionClick()`. No app restart required.

### 2.3 Hardware Sensor Bridge Matrix
- **Tiles:** 2x2 grid of frosted glass cards (`CyraCard`).
- **State Indicators:**
  - **Connected:** Emerald Mint pulse beacon (`#34D399`) with live BPM / cadence telemetry.
  - **Scanning:** Pulsing Laser Cyan border (`#39E9FF`) with micro-spinner.
  - **Disconnected:** Slate dim icon (`#64748B`) with instant "Pair" tactile action.

### 2.4 Biometric Vault & Privacy Card
- **Security Indicator:** Shield icon with green lock indicating local AES-256 encryption.
- **Zero Cloud Leak Guarantee:** Prominent privacy badge explaining that no biometrics leave the device.
- **Data Export:** Instant "Export JSON/FIT" button with progress indicator and share sheet trigger.

### 2.5 Settings List Items (`CyraListTile`)
- **Structure:** Left category icon with colored squircle background, center title (`Outfit` 16px Medium) + subtitle (`Outfit` 13px Regular, `#94A3B8`), right trailing switch or chevron.
- **Switches:** Custom cyber switches with cyan glowing track when active.

---

## 3. Strict Rules & Anti-Patterns

- ❌ **No Default Flutter Switch / Checkbox:** Always use themed Cyber-Athletics toggle switches with cyan glowing thumbs and haptic feedback.
- ❌ **No Plain Gray Borders:** Dividers between settings groups must use `tokens.json` obsidian border (`#1E293B`) or 1px specular alpha borders.
- ❌ **No Un-categorized Megalists:** Settings must be cleanly segmented into visual glass card groups.
