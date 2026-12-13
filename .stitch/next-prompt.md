---
page: settings
---
A Clean Apple HIG "Profile, Settings & Integrations" screen for RunCyra Athletics matching `.stitch/DESIGN.md` and `lib/theme/app_theme.dart`, featuring athlete bio stats, app experience preferences, Strava OAuth & AWS Cloud Backup sync status, Help & Support (`mailto:support@runcyra.com`), and hardware-backed security status.

**DESIGN SYSTEM (REQUIRED — CLEAN APPLE HIG):**
- Platform: Responsive iOS & Desktop Web (`390px` mobile and `1280px` desktop viewports)
- Theme: Clean Apple HIG Light Grouped Surface (zero sci-fi glows, zero holographic overlays, zero dark obsidian canvases)
- Background Canvas: iOS `systemGroupedBackground` (`#F2F2F7`)
- Surface Cards: Crisp pure white cards (`#FFFFFF`) with `16px–20px` border radius, hairline `1px` border (`rgba(0, 0, 0, 0.08)`), subtle soft elevation shadow (`0 4px 12px rgba(0, 0, 0, 0.04)`)
- Elevated Sub-surfaces: `#E5E5EA` (`systemGray5`) for segmented controls, inactive switches, and nested pills
- Primary Accent: Track Orange (`#FF5E3A`) for primary athletic CTAs and System Blue (`#007AFF`) for navigation, interactive controls, and focus rings
- Secondary Accents: Apple Accessible Green (`#248A3D`) for connected sensors & healthy sync, Apple Accessible Amber (`#D97706`) for streaks/warnings, Cardio Pink (`#FF2D55`) for HR/cardio metrics
- Text Primary: `#1C1C1E`
- Text Secondary: `#6C6C70` and Tertiary: `#8E8E93`
- Fonts: `-apple-system, BlinkMacSystemFont, "SF Pro Display", "Outfit", sans-serif` with `font-variant-numeric: tabular-nums` for metrics
- Layout: `16px–20px` mobile horizontal margins (`max-width: 1120px` centered grid on `1280px` desktop), `16px` card padding, minimum `44x44px` touch targets, WCAG AA contrast (`>= 4.5:1`)

**Page Structure:**
1. **Top Navigation Bar:** Large Apple-style `Settings` header with back link to `today.html`, subtitle `Athlete Account • Secured`, and `Done` link (`#007AFF`) back to `today.html`.
2. **Athlete Identity Card (`#FFFFFF`):** Compact grouped card showing circular athlete avatar, name (`Pavel Novosad`), primary discipline badge (`100m / 200m • Prague`), and quick chevron row linking to `personal-bests.html`.
3. **App Preferences (`CyraSegmentedControl`):** Clean `#E5E5EA` segmented control for default `AthleteAppMode` (**Simple** / **Athlete** / **Experimental Game**), plus Reduced Motion & Haptic Feedback native toggles (`#248A3D` active track).
4. **Connected Telemetry & AWS Cloud Sync:** Clean white grouped rows for **Strava OAuth Sync** (`Connected • Auto-Replan Active`), **AWS Cloud Backup** (`Encrypted • Synced 2m ago`), and **Apple Health / Garmin** toggles.
5. **Security & Help & Support:** Grouped rows with `#248A3D` shield badge confirming **SPKI TLS Pinning**, **Biometric Fail-Closed Lock**, plus **Help & Support** (`mailto:support@runcyra.com?subject=RunCyra%20Support`) row.
6. **Bottom Navigation Dock (Mobile) / Top Rail (Desktop):** Consistent 4-tab primary navigation linking to `today.html`, `training.html`, `nutrition.html`, and `settings.html`, plus secondary links to `map.html`, `wellness.html`, and `rankings.html`.
