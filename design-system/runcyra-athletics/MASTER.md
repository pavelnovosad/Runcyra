# RunCyra Athletics Master Design System Specification

> **LOGIC:** When building or updating a specific screen or module, first consult `design-system/runcyra-athletics/pages/[page-name].md`.
> If that file exists, its component-specific rules **override** this Master file.
> Otherwise, strictly adhere to the guidelines and tokens defined below.
>
> **Brand Guidelines & Asset Catalog:** See [`brand/BRAND_GUIDELINES.md`](brand/BRAND_GUIDELINES.md) & [`brand/ASSET_CATALOG.md`](brand/ASSET_CATALOG.md) (All 26 Discipline Icons, 9 Logo Variants, 10 Launch Cards, Splash & Onboarding Visuals, 9 State SVGs)
> **Empty, Error & Loading States Kit:** See [`EMPTY_ERROR_STATES_KIT.md`](EMPTY_ERROR_STATES_KIT.md) (CyraEmptyState, CyraErrorState with Retry, CyraProgress, CyraSkeleton, Bilingual Copy Matrix) & Checklist [`../../docs/EMPTY_ERROR_STATES_CHECKLIST.md`](../../docs/EMPTY_ERROR_STATES_CHECKLIST.md)
> **Onboarding Flow Kit:** See [`ONBOARDING_FLOW_KIT.md`](ONBOARDING_FLOW_KIT.md) (WelcomeOnboardingScreen, 4-Step Carousel SVGs, Language Switcher EN-First, WCAG AA)
> **Social Share Kit:** See [`SOCIAL_SHARE_KIT.md`](SOCIAL_SHARE_KIT.md) (Stories 9:16 & Feed 1:1 Result Cards, Slit-Scan Photo-Finish, Safe Zones, Deep Link QR)
> **Motion & Micro-Interactions Kit:** See [`MOTION_KIT.md`](MOTION_KIT.md) (Snappy Deceleration, Easing Tokens, Screen Transitions, Micro-Interactions, Haptic Matrix, 36-Screen Choreography)
> **Dark Mode & Theming Kit:** See [`DARK_MODE_KIT.md`](DARK_MODE_KIT.md) (Obsidian Cyber-Dark & Olympic Daylight Light Mode, WCAG AA, CyraSegmentedControl, 36-Screen Adaptation)
> **Notification & Engagement Kit:** See [`NOTIFICATION_KIT.md`](NOTIFICATION_KIT.md) (Push & In-App HUD Banners, Haptic Choreography, Circadian Quiet Hours, Deep Link Schema runcyra://)
> **Widgets & Live Activities Kit:** See [`WIDGETS_KIT.md`](WIDGETS_KIT.md) (iOS Live Activities & Dynamic Island, Android 4x2/2x2 Widgets, Watch Complications & Tiles, 1Hz Thermal Budget, Deep Link runcyra://)
> **App Icon & Launch Screen Kit:** See [`APP_ICON_KIT.md`](APP_ICON_KIT.md) (Android Adaptive 108dp Layers, iOS 18 Tinted/Dark/Light Icons, Splash API, Zero-FOIT Cold Boot) & Checklist [`../../docs/APP_ICON_LAUNCH_CHECKLIST.md`](../../docs/APP_ICON_LAUNCH_CHECKLIST.md)
> **App Preview Video Storyboard:** See [`APP_PREVIEW_VIDEO_STORYBOARD.md`](APP_PREVIEW_VIDEO_STORYBOARD.md) (30s 60 FPS Preview Video, 7-Scene Narrative Arc, EN/CS Bilingual Subtitles, Keyframe SVGs, FFmpeg Encodings)
> **Year-in-Review & Apex Ledger Kit:** See [`YEAR_IN_REVIEW_KIT.md`](YEAR_IN_REVIEW_KIT.md) (7-Card Wrapped Storytelling Flow, 1080x1920 Story SVGs, PR Laurels, Streak Heatmap, Deep Link runcyra://review/<year>)
> **Store Launch Kit & Readiness Package:** See [`../../docs/STORE_LAUNCH_KIT.md`](../../docs/STORE_LAUNCH_KIT.md) & [`../../docs/APP_STORE_READINESS_GUIDE.md`](../../docs/APP_STORE_READINESS_GUIDE.md)
> **Codebase Migration Prescription:** See [`SCREEN_MIGRATION_PRESCRIPTION.md`](SCREEN_MIGRATION_PRESCRIPTION.md)
> **Design Implementation Audit (36 Screens):** See [`../../docs/DESIGN_IMPLEMENTATION_AUDIT.md`](../../docs/DESIGN_IMPLEMENTATION_AUDIT.md)
> **Accessibility & Inclusive UX Kit:** See [`ACCESSIBILITY_KIT.md`](ACCESSIBILITY_KIT.md) (WCAG AA/AAA Dual-Theme Audit, 44x44 Touch Targets, Screen Reader Semantics EN/CS, Dynamic Type, Reduced-Motion) & Checklist [`../../docs/ACCESSIBILITY_CHECKLIST.md`](../../docs/ACCESSIBILITY_CHECKLIST.md)
> **New User UX & Localization Audit:** See [`../../docs/UX_WALKTHROUGH_AND_LOCALIZATION_PRESCRIPTION.md`](../../docs/UX_WALKTHROUGH_AND_LOCALIZATION_PRESCRIPTION.md)

### Module Specification Directory Index
- Core Hubs: [`pages/today.md`](pages/today.md) • [`pages/athletics.md`](pages/athletics.md) • [`pages/training.md`](pages/training.md) • [`pages/command_deck.md`](pages/command_deck.md)
- Performance & Health: [`pages/wellness.md`](pages/wellness.md) • [`pages/nutrition.md`](pages/nutrition.md) • [`pages/map_conquest.md`](pages/map_conquest.md)
- Community & System: [`pages/social.md`](pages/social.md) • [`pages/profile_settings.md`](pages/profile_settings.md) • [`pages/onboarding_setup.md`](pages/onboarding_setup.md) • [`pages/security_integrity.md`](pages/security_integrity.md)

---

**Project:** RunCyra Athletics & Olympic Performance Ecosystem  
**Design Paradigm:** Clean Apple HIG (iOS Grouped Light Surface)  
**Source of Truth:** `lib/theme/app_theme.dart` (`AppTheme`) & `.stitch/DESIGN.md`  
**Version:** 4.0.0  
**Updated:** 2026-12-12  

---

## 1. Design Philosophy & Aesthetic Identity

RunCyra combines Olympic sports science precision with a crisp, daylight-legible Apple Human Interface Guidelines experience:

- **iOS Grouped Light Canvas:** Clean `systemGroupedBackground` (`#F2F2F7`) with pure white (`#FFFFFF`) Bento cards, hairline `rgba(0, 0, 0, 0.08)` borders, and soft shadows (`rgba(0, 0, 0, 0.04)`) — zero sci-fi glow clutter and zero `#050816` dark canvases.
- **Accessible Apple Accents:** Track Orange (`#FF5E3A`) for primary athletic actions & running, Apple System Blue (`#007AFF`) for navigation & focus rings, Accessible Green (`#248A3D`) for wellness, nutrition & connected sensors, Accessible Amber (`#D97706`) for streaks & trophies, and Cardio Pink (`#FF2D55`) for heart rate & social duels.
- **Tactile Restraint & Daylight Contrast:** Maximum legibility outdoors with WCAG AA contrast ($\ge 4.5:1$); secondary/elevated surfaces use `#E5E5EA` (`systemGray5`).
- **Athletic Tabular Typography:**
  - **SF Pro / Outfit:** Geometric, highly legible UI typography for headers, controls, and descriptions.
  - **Tabular Figures:** Always apply `FontFeature.tabularFigures()` (`font-variant-numeric: tabular-nums`) on split times, pace, heart rate, and leaderboards.
- **Zero-Friction Micro-Interactions:** Snappy spring tap feedback with physical haptic impulse (`HapticFeedback.selectionClick()`) and strict honor of `MediaQuery.disableAnimationsOf(context)` / `prefers-reduced-motion`.

---

## 2. Global Color Tokens

### 2.1 Primitive & Shell Palette (Clean Apple HIG)

| Token | Value | Role & Description | Contrast / Notes |
|---|---|---|---|
| `--color-shell-bg` | `#F2F2F7` | iOS `systemGroupedBackground` canvas (`AppTheme.shellBackground`) | Light grouped canvas |
| `--color-shell-surface` | `#FFFFFF` | Pure crisp white card (`AppTheme.shellSurface`) | Primary Bento container |
| `--color-shell-surface-alt` | `#E5E5EA` | Subtle elevated surface / `systemGray5` (`AppTheme.shellSurfaceAlt`) | Segmented controls, pills |
| `--color-shell-border` | `rgba(0, 0, 0, 0.08)` | Hairline structural border (`AppTheme.shellBorder`) | Subtle card outline |
| `--color-shell-text` | `#1C1C1E` | Primary Apple label (`AppTheme.shellText`) | > 16:1 on `#FFFFFF` (AAA) |
| `--color-shell-muted` | `#6C6C70` | Secondary Apple label (`AppTheme.shellMuted`) | >= 4.7:1 on `#F2F2F7` (AA) |
| `--color-shell-dim` | `#8E8E93` | Tertiary Apple label (`AppTheme.primaryGray`) | Metadata & hints |

### 2.2 Semantic Module Accents

| Token | Hex | Purpose / Discipline |
|---|---|---|
| `--color-accent-training` | `#FF5E3A` | Track Orange — primary athletic CTAs, running, GPS workouts |
| `--color-accent-navigation` | `#007AFF` | Apple System Blue — navigation, interactive links, focus rings |
| `--color-accent-wellness` | `#248A3D` | Apple Accessible Green — recovery readiness, connected sensors, nutrition |
| `--color-accent-social` | `#FF2D55` | Apple Cardio Pink — heart rate, high-intensity efforts, duels |
| `--color-accent-gold` | `#D97706` | Apple Accessible Amber — personal bests, streaks, cautions |

### 2.3 Status & Telemetry Indicators

| Token | Hex | Purpose |
|---|---|---|
| `--color-success` | `#248A3D` | Recovery optimal, connected sensor, healthy sync |
| `--color-warning` | `#D97706` | Elevated fatigue, caution zone, near threshold |
| `--color-danger` | `#FF2D55` | Critical strain, alert state, destructive confirmations |
| `--color-info` | `#007AFF` | Telemetry sync, guidance links, focus indicators |

### 2.4 Legacy Dark Mode Reference (`DARK_MODE_KIT.md`)
Clean Apple HIG Light Surface (`#F2F2F7` / `#FFFFFF`) is the canonical production theme across all active screens on `redesign/clean-apple-ui`. For historical Obsidian / dark-surface reference mappings, see [`DARK_MODE_KIT.md`](DARK_MODE_KIT.md).

---

## 3. Typography Scale & Specifications

### 3.1 Font Families
- **Primary Body / UI:** `Outfit`, sans-serif (Google Fonts)
- **Athletic Telemetry / Metrics:** `Barlow Condensed`, sans-serif (Google Fonts)

### 3.2 Type Scale

| Level | Font | Size | Weight | Line Height | Tracking | Usage |
|---|---|---|---|---|---|---|
| **Display Large** | Outfit | 34px | 700 (Bold) | 1.10 | -0.5px | Screen hero titles |
| **Display Medium** | Outfit | 28px | 700 (Bold) | 1.15 | -0.3px | Section highlights |
| **Headline Medium** | Outfit | 20px | 600 (SemiBold) | 1.30 | -0.1px | Modal and card headers |
| **Title Medium** | Outfit | 16px | 600 (SemiBold) | 1.45 | 0.0px | List item titles, tabs |
| **Body Large** | Outfit | 16px | 400 (Regular) | 1.55 | 0.1px | Descriptive paragraphs |
| **Body Medium** | Outfit | 14px | 400 (Regular) | 1.50 | 0.1px | Standard text |
| **Eyebrow / Overline** | Barlow Condensed | 13px | 700 (Bold) | 1.00 | 1.8px | Uppercase section tag |
| **Metric Hero** | Barlow Condensed | 52px | 800 (ExtraBold) | 0.95 | -1.0px | Massive pace / time stats |
| **Metric Large** | Barlow Condensed | 34px | 700 (Bold) | 1.00 | -0.5px | Primary stat cards |
| **Metric Medium** | Barlow Condensed | 24px | 600 (SemiBold) | 1.05 | -0.2px | Secondary stats & splits |

---

## 4. Spacing, Elevation & Glass Surface Standards

### 4.1 Spacing Tokens
- `--space-2xs`: `4px` (tight icon gaps)
- `--space-xs`: `8px` (pill padding, inline spacing)
- `--space-sm`: `12px` (card internal elements)
- `--space-md`: `16px` (standard card padding)
- `--space-lg`: `20px` (screen padding, large cards)
- `--space-xl`: `28px` (section gaps)
- `--space-2xl`: `40px` (hero separation)

### 4.2 Elevation Levels (`CyraElevation`)

```
Level   Shadow 1 (Key)                   Shadow 2 (Ambient)                Border Alpha
e0      None                             None                              6% (rgba(0,0,0,0.06))
e1      0 4px 12px rgba(0,0,0, 0.04)     0 1px 3px rgba(0,0,0, 0.03)     6%
e2      0 8px 18px rgba(0,0,0, 0.06)     0 2px 8px rgba(0,0,0, 0.04)     8%
e3      0 12px 26px rgba(0,0,0, 0.07)    0 4px 12px rgba(0,0,0, 0.05)    8%
e4      0 16px 32px rgba(0,0,0, 0.08)    0 6px 16px rgba(0,0,0, 0.06)    10%
```

### 4.3 Clean Apple HIG Light Surface Recipe
```css
background: #FFFFFF;
border: 1px solid rgba(0, 0, 0, 0.06);
box-shadow: 0 4px 12px rgba(0, 0, 0, 0.04);
border-radius: 18px;
```

---

## 5. Micro-Interactions & Animation Guidelines

1. **Tap Press-Down:** Scale down to `0.96` (buttons) or `0.97` (cards) over `120ms` via `Curves.easeOutCubic`.
2. **Haptic Feedback:** Trigger `HapticFeedback.selectionClick()` on every state toggle, button press, and tab switch. Trigger `HapticFeedback.mediumImpact()` on record breaks or critical alerts.
3. **Motion Adaptation:** Wrap animations in `AppMotion.adapt(context, duration)`:
   ```dart
   if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
     // Skip transitions, jump to final state
   }
   ```
4. **Number Count-Up:** Animated tween from 0 to target over `900ms` using `Curves.easeOutQuint`.

> **Comprehensive Motion Architecture:** For complete easing curve tokens, duration scales, screen transitions, pull-to-refresh mechanics, shimmer skeletons, haptic pairing matrix, and screen-by-screen choreography across all 36 screens, refer to [`MOTION_KIT.md`](MOTION_KIT.md).

---

## 6. Anti-Patterns (STRICTLY FORBIDDEN)

- ❌ **No Dark Obsidian Clutter on Primary Surfaces:** Primary screens use Clean Apple Grouped Light Canvas (`#F2F2F7`) and crisp `#FFFFFF` cards (`18px` radius, hairline `rgba(0,0,0,0.06)` border).
- ❌ **No Ad-Hoc Heavy BoxShadows:** Use subtle Apple elevation tokens (`rgba(0,0,0,0.04)`–`0.08`) without neon/sci-fi blooms.
- ❌ **No Raw Colors.green / Colors.red:** Use `AppTheme.success`, `AppTheme.danger`, `AppTheme.warning`.
- ❌ **No Un-styled CircularProgressIndicator:** Use `CyraSkeleton` or accessible system-accent indicator.
- ❌ **No Missing Haptic & Keyboard Feedback:** Every interactive element must provide tactile touch response and keyboard focus rings (`2.0px #007AFF`).
- ❌ **No Text Contrast < 4.5:1:** All body and label text must pass WCAG AA standards (`#1C1C1E` / `#6C6C70` on `#FFFFFF` and `#F2F2F7`).

---

## 7. Pre-Delivery Quality Checklist

- [ ] Typographic hierarchy verified (SF Pro Display/Text & Outfit + tabular numeric metrics).
- [ ] No layout shift during data load (use `CyraSkeleton`).
- [ ] Tap press feedback and keyboard `Focus` indicators (`2.0px #007AFF`) on all interactive controls.
- [ ] Crisp `#FFFFFF` cards with subtle `rgba(0, 0, 0, 0.06)` borders on `#F2F2F7` grouped light canvas.
- [ ] Responsive grid parity across `390px` mobile and `1280px` desktop viewports.
- [ ] Reduced-motion preference respected globally (`AppMotion.reduced`).
- [ ] Minimum 44x44 dp touch targets on all interactive elements with min 8dp spacing.
- [ ] WCAG AA (>= 4.5:1) verified in both Dark and Light modes (`DARK_MODE_KIT.md`).
- [ ] Screen reader semantics and 200% dynamic type scaling verified (`ACCESSIBILITY_KIT.md`).
- [ ] Widgets and Live Activities comply with 1Hz thermal budget and tabular figures (`WIDGETS_KIT.md`).
- [ ] App Icons adhere to Android 108dp adaptive rules, iOS 18 tinted specs, and zero-FOIT launch screens (`APP_ICON_KIT.md`).
- [ ] App Preview Video conforms to 30.0s 60 FPS timing, Guideline 2.3.3, and keyframe SVGs (`APP_PREVIEW_VIDEO_STORYBOARD.md`).
- [ ] Year-in-Review Apex Ledger adheres to 1080x1920 story safe zones, 15s card timer, and cryptographic QR deep links (`YEAR_IN_REVIEW_KIT.md`).

---

## 8. Ambient Surfaces: Widgets & Live Activities Standards

RunCyra extends its telemetric sports science beyond the application sandbox onto ambient system surfaces:

### 8.1 iOS Live Activities & Dynamic Island
- **Active Workout Lock Screen:** Expanded glassmorphic obsidian HUD displaying split timer, heart rate gauge (zones Z1–Z5), pace, and distance with tactile App Intent pause/lap buttons.
- **Dynamic Island:** Four morphing states (Compact Leading pacer chevron, Compact Trailing split timer, Minimal heart rate pulse dot, Expanded 4-quadrant telemetric HUD).
- **Thermal & Battery Envelope:** Timer rendered natively via `Text(timerInterval: ...)`, zero background polling, max 1 state push per 5 seconds.

### 8.2 Android Glance Widgets
- **4x2 Today Readiness & Plan:** Dual-panel widget presenting circadian recovery gauge, overnight HRV baseline, next workout card, and 1-tap "Ignite" launcher.
- **2x2 Quick Start Ignition:** Instant track session trigger displaying current discipline and Olympic gold streak count.
- **4x2 Weekly Volume & Turf Conquest:** 7-day distance bar chart with territory conquest status.
- **Dual-Theme Support:** Automatic adaptation to Obsidian Dark (`#070B19`) and Olympic Daylight (`#FFFFFF`) per `DARK_MODE_KIT.md`.

### 8.3 Smartwatch Complications (Apple Watch & Wear OS)
- **Circular Gauge:** At-a-glance recovery score (0–100%) with color-coded arc.
- **Corner / Modular:** Live heart rate zone and split countdown.
- **Wrist Tile:** Ambient full-screen dial with 1-tap track session launch.

> **Comprehensive Ambient Specification:** For exact geometry, ActivityKit state payloads, Glance resizing rules, and bilingual copy matrix, refer to [`WIDGETS_KIT.md`](WIDGETS_KIT.md).

---

## 9. Platform Entry: App Icon & Launch Screen Standards

The launcher icon and cold-boot sequence represent the sovereign entry point into RunCyra:

### 9.1 Android Adaptive Icons & Material You
- **Layered Architecture:** $108\times 108\text{ dp}$ viewport with strictly enclosed $72\text{ dp}$ circular safe zone centered at $(54, 54)$ dp. Outer $18\text{ dp}$ perimeter is mask-agnostic margin.
- **Dynamic Theming (Android 13+):** Monochrome vector silhouette (`#FFFFFF` on transparent canvas) dynamically recolored by Android Monet engine according to system wallpaper.
- **OEM Mask Parity:** Guaranteed zero-clipping across Google Pixel (circle), Samsung One UI (squircle), and Xiaomi (rounded rectangle).

### 9.2 iOS 18 App Icon System
- **Master Submission:** $1024\times 1024\text{ px}$ square PNG without alpha channel and zero pre-baked corner rounding.
- **Three Core Appearances:**
  - **Dark Mode:** Deep obsidian canvas (`#070B19`) with 2px specular luxury bevel rim and electric neon monogram.
  - **Light Mode:** Daylight porcelain canvas (`#F8FAFC`) with calibrated drop shadow for light wallpapers.
  - **Tinted Mode:** Neutral charcoal canvas (`#1C1C1E`) with two-tone luminance mask dynamically tinted by iOS 18 SpringBoard.

### 9.3 Launch Screen & Zero-FOIT Cold Boot
- **Android 12+ Splash API:** `windowSplashScreenBackground` set to `@color/surface_dark` / `@color/surface_light`, $288\text{ dp}$ icon circular envelope, and branding watermark.
- **iOS Storyboard:** Exact coordinate lock between native vector launch screen and Flutter `WelcomeOnboardingScreen` hero emblem.
- **Cold Boot Hand-Off:** 300ms `t.exit` cross-fade (`easeCubicEmphasized`) ensuring zero white/black flash of unstyled content during Flutter/Unity engine boot.

> **Comprehensive Icon & Splash Specification:** For asset matrices, XML templates, and store checklists, refer to [`APP_ICON_KIT.md`](APP_ICON_KIT.md) and [`../../docs/APP_ICON_LAUNCH_CHECKLIST.md`](../../docs/APP_ICON_LAUNCH_CHECKLIST.md).

---

## 10. Store Media: 30s App Preview Video Standards

High-conversion animated showcase for Apple App Store Previews and Google Play Promo media:

### 10.1 7-Scene Narrative Arc (Strictly 30.00s / 1800 Frames @ 60 FPS)
- **Scene 01 (00:00–03.5):** Sovereign Monogram Ignition & Velocity Wings reveal (Hook).
- **Scene 02 (03.5–08.0):** Live 1/1000s sprint telemetry, Dynamic Island HUD, and Zone 4 heart rate.
- **Scene 03 (08.0–12.5):** 3D radar topography, GPS RTK route, and regional track sector conquest.
- **Scene 04 (12.5–17.5):** Photoreal 3D Olympic stadium, 2000 FPS slit-scan gate, and video referee verdict.
- **Scene 05 (17.5–22.0):** Gold laurel personal best milestone, 3D muscle load atlas, and recovery score.
- **Scene 06 (22.0–26.5):** 4x100m community relays, 1080x1920 Story cards, and verified QR deep links.
- **Scene 07 (26.5–30.0):** Sovereign CTA ("Ignite Your Apex"), App Store & Google Play badges, and 100% Offline Vault trust seal.

### 10.2 Technical Compliance & Guidelines
- **App Store Guideline 2.3.3:** Strictly real in-app UI footage, zero real-world footage outside device simulation, no price mentions.
- **Encoding:** Apple ProRes 422 HQ master, H.264 / HEVC Level 4.2+ export, stereo AAC 48kHz audio.

> **Comprehensive Video Specification:** For frame timestamps, SFX choreography, bilingual subtitles, and keyframe SVGs, refer to [`APP_PREVIEW_VIDEO_STORYBOARD.md`](APP_PREVIEW_VIDEO_STORYBOARD.md).

---

## 11. Annual Retrospective: Year-in-Review & Apex Ledger Standards

Personalized seasonal Wrapped retrospective celebrating an athlete's annual accomplishments:

### 11.1 7-Chapter Storytelling Arc (1080x1920 Portrait Stories)
- **Chapter 01 (Volume):** Annual distance, active hours, elevation climbed, and metabolic equivalents.
- **Chapter 02 (Records):** Hall of Fame personal bests crushed with Olympic gold laurels and split deltas.
- **Chapter 03 (Consistency):** Unbroken training streaks, 365-day activity density heatmap, and chronotype.
- **Chapter 04 (Discipline):** Primary event specialization (e.g. 100m sprint), World Athletics scoring points.
- **Chapter 05 (Territory):** Stadium sectors conquered, regional course crowns, and club relay contributions.
- **Chapter 06 (Biometrics):** Circadian recovery score, resting heart rate bradycardia, and overnight HRV peaks.
- **Chapter 07 (Apex Persona):** Annual archetype classification, quad metric summary, and cryptographic QR verification.

### 11.2 Interaction Mechanics & Social Sharing
- **Story Navigation:** Segmented progress bar (15s auto-advance per card), tap-to-step, touch-and-hold to pause and inspect tabular data.
- **Export Parity:** 1080x1920 px with safe zones (top 150px, bottom 220px) for Instagram Stories, TikTok, and native share sheets.
- **Deep Link Architecture:** `runcyra://review/<year>` (e.g. `runcyra://review/2026`).

> **Comprehensive Year-in-Review Specification:** For exact card typography, ARB copy matrices, and SVG templates, refer to [`YEAR_IN_REVIEW_KIT.md`](YEAR_IN_REVIEW_KIT.md).

