# Design System: RunCyra Athletics (Clean Apple HIG UI)
**Project ID:** 800580698834251629
**Design Paradigm:** Clean Apple Human Interface Guidelines (iOS Grouped Light Surface)
**Source of Truth:** `lib/theme/app_theme.dart` (`AppTheme`) & `lib/screens/profile/sensor_unlock_hub_screen.dart`

---

## 1. Visual Theme & Atmosphere
RunCyra's `redesign/clean-apple-ui` branch uses a crisp, minimalist, Apple HIG athletic interface — zero sci-fi glow clutter, zero holographic overlays, and maximum legibility outdoors:
- **Primary Canvas:** Apple iOS `systemGroupedBackground` (`#F2F2F7`).
- **Cards & Containers:** Crisp pure white cards (`#FFFFFF`) with rounded corners (`16–20px`), hairline `1px` / `0.8px` borders (`rgba(0, 0, 0, 0.06)`), and subtle soft drop shadows (`rgba(0, 0, 0, 0.04)`).
- **Elevated Sub-surfaces:** `#F2F2F7` and `systemGray5` (`#E5E5EA`) for nested pills, chips, and segmented controls.

---

## 2. Color Palette & Roles

### Shell & Canvas
- **Grouped Canvas Background** (`#F2F2F7`) – Primary screen scaffold (`AppTheme.shellBackground`).
- **Crisp Card Surface** (`#FFFFFF`) – Primary card and list container (`AppTheme.shellSurface`).
- **Subtle Elevated Surface** (`#E5E5EA`) – Secondary pills, inactive switches, and dividers (`AppTheme.shellSurfaceAlt`).
- **Hairline Border** (`rgba(0, 0, 0, 0.06)` – `0.08`) – Subtle card and separator outline.
- **Primary Label** (`#1C1C1E`) – Headlines, titles, and primary metric values (`AppTheme.shellText`).
- **Secondary Label** (`#6C6C70`) – Subtitles, metadata, and descriptions (`AppTheme.shellMuted`).
- **Tertiary Label** (`#8E8E93`) – Captions, timestamps, and hints (`AppTheme.primaryGray`).

### Semantic Apple Accents
- **Track Orange** (`#FF5E3A`) – Primary athletic action CTAs and running highlights (`AppTheme.trackOrange`).
- **Apple System Blue** (`#007AFF`) – Primary navigation, interactive links, and focus accents (`AppTheme.blueAccent`).
- **Apple Accessible Green** (`#248A3D`) – Connected sensors, recovery readiness, and positive deltas.
- **Apple Accessible Amber** (`#D97706`) – Streak cues, warnings, and caution states.
- **Apple Pink / Cardio** (`#FF2D55`) – Heart rate, intensity, and cardio accents (`AppTheme.magentaAccent`).

---

## 3. Typography & Layout Principles
- **Tabular Metrics:** Always use `FontFeature.tabularFigures()` for times, pace, heart rate, and leaderboard scores.
- **AppBar:** Transparent or `#F2F2F7` / `#FFFFFF` background, `elevation: 0`, `surfaceTintColor: Colors.transparent`, `#1C1C1E` foreground ink.
- **Zero Sci-Fi Clutter:** Never use `AppCinematicBackground`, `HolographicShine`, `GlowEffect`, `HoloWireframeSkeleton`, or `#050816` dark sci-fi canvases on Clean Apple UI screens.
