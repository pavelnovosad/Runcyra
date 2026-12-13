# RunCyra Athletics – Empty, Error & Loading States Kit
## Architecture, Vector Visuals, Copywriting & Remediation Prescription

> **Design Paradigm:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `design-system/runcyra-athletics/MASTER.md` & `tokens.json`  
> **Audit Finding Remediation:** Resolves 23 unstyled `CircularProgressIndicator` instances and 36 missing state handlers identified in [`../../docs/DESIGN_IMPLEMENTATION_AUDIT.md`](../../docs/DESIGN_IMPLEMENTATION_AUDIT.md).  
> **Target Audience:** Flutter Frontend Engineering Team, UX Writers & QA Specialists  
> **Language Standard:** English-First (Mandatory) with centralized localization key bindings.

---

## 1. Executive Summary & Design System Rationale

In high-performance sports science applications, user state transitions are critical touchpoints. When a screen is blank, data fails to fetch, or a sensor disconnects, raw system defaults (such as unstyled spinners, blank black canvases, or generic red error text) shatter user immersion and erode athletic trust.

The **Cyber-Athletics Luxury States Kit** establishes a deterministic, resilient, and visually inspiring state framework composed of four core pillars:

1. **`CyraEmptyState`:** Celebrates fresh starts and rest cycles. Delivers zero-guilt, kinetic motivation paired with a prominent primary Call-to-Action (CTA) and handcrafted vector illustrations.
2. **`CyraErrorState`:** Replaces unhandled exceptions and silent failures with transparent diagnostics, offline awareness, and an explicit, tactile **Retry Action Button** with automatic haptic feedback.
3. **`CyraProgress` & `CyraCircularGauge`:** Replaces raw, unstyled `CircularProgressIndicator` instances with branded neon cyan glow loops, athletic split-gauge rings, and progress bars.
4. **`CyraSkeleton`:** Eliminates layout shifts and blank loading pauses by rendering shimmering obsidian/glass silhouette placeholders matching exact card geometries.

---

## 2. Component Anatomy & Visual Standards

All state components inherit the foundational **Cyber-Athletics Luxury** tokens:

- **Background Canvas:** Deep Obsidian (`#030712`, `#070B19`) with optional ambient discipline glow.
- **Surface Elevation:** Frosted glass backing with 1px specular highlight rim (`rgba(255, 255, 255, 0.08)` to `0.14`).
- **Typography:** Dual-font pairing:
  - Headers & Body: **Outfit** (`titleMedium`, `bodyMedium`).
  - Diagnostic Codes, Splits & Metrics: **Barlow Condensed** (`metricMedium`, `eyebrow`).
- **Haptic Feedback:** Mandatory `HapticFeedback.selectionClick()` on all interactive CTAs and retry actions.

```
┌───────────────────────────────────────────────────────────────┐
│                    CYRA STATE CONTAINER                       │
│                                                               │
│   ┌───────────────────────────────────────────────────────┐   │
│   │                 VECTOR SVG ARTWORK                    │   │
│   │               (360x260 Scalable Vector)               │   │
│   │          Discipline Ambient Glow & Halo Ring          │   │
│   └───────────────────────────────────────────────────────┘   │
│                                                               │
│                     TITLE (Outfit Bold)                       │
│             e.g. "SECTOR MAP DORMANT // UNCLAIMED"            │
│                                                               │
│               DESCRIPTION / REASONING (Outfit Regular)        │
│          "No territorial sectors claimed in your vicinity.    │
│           Step onto the track and log a sprint to capture."   │
│                                                               │
│   ┌───────────────────────────────────────────────────────┐   │
│   │ [!] ERR_GPS_TIMEOUT_408 (Barlow Eyebrow Pill)         │   │  <- Error only
│   └───────────────────────────────────────────────────────┘   │
│                                                               │
│   ┌───────────────────────────────────────────────────────┐   │
│   │   [ PRIMARY ACTION / RETRY BUTTON ] (CyraButton)      │   │
│   └───────────────────────────────────────────────────────┘   │
│                                                               │
│         [ Secondary Action / Dismiss / Offline Mode ]         │
└───────────────────────────────────────────────────────────────┘
```

---

## 3. Vector Illustration Asset Suite (`brand/illustrations/states/`)

Nine dedicated vector SVG illustrations have been handcrafted for this kit, stored in `design-system/runcyra-athletics/brand/illustrations/states/` (and mirrored in `design-system/brand/illustrations/states/`).

| Filename | Dimensions | Theme & Accent Tokens | Semantic Screen Binding | Description |
|---|---|---|---|---|
| `empty_today_schedule.svg` | 360 x 260 | Emerald Mint (`#34D399`) & Laser Cyan (`#39E9FF`) | `TodayScreen`, `RestDayView` | Rejuvenation pod, celestial track arch, calm HRV vital pulse. Signifies active rest and zero guilt. |
| `empty_training_log.svg` | 360 x 260 | Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`) | `TrainingScreen`, `ActivityHistoryScreen` | Olympic tartan track starting blocks, laser alignment beam, chronometer reticle, thrust chevron. |
| `empty_map_conquest.svg` | 360 x 260 | Laser Cyan (`#39E9FF`) & Royal Blue (`#3778FF`) | `MapScreen`, `TurfConquestScreen` | Isometric 3D topography radar mesh, sweeping scan cone, unclaimed hexagonal nodes, GPS beacon. |
| `empty_stats_analytics.svg` | 360 x 260 | Laser Cyan (`#39E9FF`) & Emerald Mint (`#34D399`) | `PersonalBestsScreen`, `AnalyticsScreen` | Clean baseline oscilloscope, floating pace/distance HUD tags, sensor calibration reticle. |
| `empty_social_leaderboard.svg` | 360 x 260 | Olympic Gold (`#F59E0B`) & Slate (`#94A3B8`) | `LeaderboardScreen`, `SocialFeedScreen` | Stepped Olympic podium pedestals (1-2-3), golden laurel crown, searching holographic scan rays. |
| `error_network_offline.svg` | 360 x 260 | Neon Crimson (`#FF4D6A`) & Laser Cyan (`#39E9FF`) | Global Network Failure, Feed Sync | Disconnected satellite dish, fragmented signal waves, local offline security vault shield. |
| `error_gps_signal.svg` | 360 x 260 | Amber Alert (`#FBBF24`) & Neon Crimson (`#FF3E55`) | GPS Tracking, Map Navigation | Satellite orbital body, disconnected beam rays, searching geo-pin reticle with caution pulse. |
| `error_hardware_sensor.svg` | 360 x 260 | Neon Crimson (`#FF4D6A`) & Laser Cyan (`#39E9FF`) | Heart Rate Strap, BLE Stride Pod | Athletic sensor chest strap pod, broken ECG rhythm wave, wireless pairing failure arcs. |
| `error_generic_failure.svg` | 360 x 260 | Neon Crimson (`#FF4D6A`) & Amber (`#F59E0B`) | System Crash, Cloud Sync, Vault Error | Fractured cyber hexagonal shield core, warning diamond, circular retry loop arrows. |

---

## 4. Technical Component Architecture (Flutter Engineering Blueprint)

To eliminate the 23 raw `CircularProgressIndicator` instances and 36 missing state widgets, the engineering team shall deploy the following standardized widgets in `lib/widgets/cyra/`.

### 4.1 `CyraEmptyState` Specification

```dart
// lib/widgets/cyra/cyra_empty_state.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../theme/app_theme.dart';
import 'cyra_button.dart';

enum CyraEmptyVariant {
  todaySchedule,
  trainingLog,
  mapConquest,
  statsAnalytics,
  socialLeaderboard,
  custom,
}

class CyraEmptyState extends StatelessWidget {
  const CyraEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.variant = CyraEmptyVariant.custom,
    this.svgAssetPath,
    this.icon,
    this.accent,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.compact = false,
  }) : assert(
         variant != CyraEmptyVariant.custom || svgAssetPath != null || icon != null,
         'Either svgAssetPath or icon must be provided for custom variant',
       );

  final String title;
  final String message;
  final CyraEmptyVariant variant;
  final String? svgAssetPath;
  final IconData? icon;
  final Color? accent;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final bool compact;

  String get _resolvedSvgPath {
    switch (variant) {
      case CyraEmptyVariant.todaySchedule:
        return 'design-system/runcyra-athletics/brand/illustrations/states/empty_today_schedule.svg';
      case CyraEmptyVariant.trainingLog:
        return 'design-system/runcyra-athletics/brand/illustrations/states/empty_training_log.svg';
      case CyraEmptyVariant.mapConquest:
        return 'design-system/runcyra-athletics/brand/illustrations/states/empty_map_conquest.svg';
      case CyraEmptyVariant.statsAnalytics:
        return 'design-system/runcyra-athletics/brand/illustrations/states/empty_stats_analytics.svg';
      case CyraEmptyVariant.socialLeaderboard:
        return 'design-system/runcyra-athletics/brand/illustrations/states/empty_social_leaderboard.svg';
      case CyraEmptyVariant.custom:
        return svgAssetPath ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveAccent = accent ?? AppTheme.accentTraining;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 20 : 32,
          vertical: compact ? 24 : 40,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Visual Header (SVG or Icon Fallback)
            if (_resolvedSvgPath.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: compact ? 220 : 320,
                  maxHeight: compact ? 160 : 230,
                ),
                child: SvgPicture.asset(
                  _resolvedSvgPath,
                  fit: BoxFit.contain,
                ),
              )
            else if (icon != null)
              Container(
                width: compact ? 72 : 96,
                height: compact ? 72 : 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: effectiveAccent.withValues(alpha: 0.08),
                  border: Border.all(color: effectiveAccent.withValues(alpha: 0.28)),
                  boxShadow: [
                    BoxShadow(
                      color: effectiveAccent.withValues(alpha: 0.20),
                      blurRadius: 28,
                    ),
                  ],
                ),
                child: Icon(icon, size: compact ? 32 : 44, color: effectiveAccent),
              ),
            SizedBox(height: compact ? 20 : 28),

            // Title
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.shellText,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 10),

            // Message
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTheme.shellMuted,
                  height: 1.5,
                ),
              ),
            ),

            // Action Buttons
            if (primaryActionLabel != null && onPrimaryAction != null) ...[
              SizedBox(height: compact ? 24 : 32),
              CyraButton.primary(
                label: primaryActionLabel!,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onPrimaryAction!();
                },
              ),
            ],
            if (secondaryActionLabel != null && onSecondaryAction != null) ...[
              const SizedBox(height: 12),
              CyraButton.ghost(
                label: secondaryActionLabel!,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onSecondaryAction!();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
```

---

### 4.2 `CyraErrorState` Specification (with Retry Callback)

```dart
// lib/widgets/cyra/cyra_error_state.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_typography.dart';
import 'cyra_button.dart';

enum CyraErrorVariant {
  networkOffline,
  gpsSignal,
  hardwareSensor,
  genericFailure,
  custom,
}

class CyraErrorState extends StatelessWidget {
  const CyraErrorState({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
    this.variant = CyraErrorVariant.genericFailure,
    this.svgAssetPath,
    this.errorCode,
    this.retryLabel = 'Retry Connection',
    this.secondaryLabel,
    this.onSecondaryAction,
    this.isRetrying = false,
    this.compact = false,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;
  final CyraErrorVariant variant;
  final String? svgAssetPath;
  final String? errorCode;
  final String retryLabel;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryAction;
  final bool isRetrying;
  final bool compact;

  String get _resolvedSvgPath {
    switch (variant) {
      case CyraErrorVariant.networkOffline:
        return 'design-system/runcyra-athletics/brand/illustrations/states/error_network_offline.svg';
      case CyraErrorVariant.gpsSignal:
        return 'design-system/runcyra-athletics/brand/illustrations/states/error_gps_signal.svg';
      case CyraErrorVariant.hardwareSensor:
        return 'design-system/runcyra-athletics/brand/illustrations/states/error_hardware_sensor.svg';
      case CyraErrorVariant.genericFailure:
        return 'design-system/runcyra-athletics/brand/illustrations/states/error_generic_failure.svg';
      case CyraErrorVariant.custom:
        return svgAssetPath ?? 'design-system/runcyra-athletics/brand/illustrations/states/error_generic_failure.svg';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 20 : 32,
          vertical: compact ? 24 : 40,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Error Illustration
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: compact ? 220 : 320,
                maxHeight: compact ? 160 : 230,
              ),
              child: SvgPicture.asset(
                _resolvedSvgPath,
                fit: BoxFit.contain,
              ),
            ),
            SizedBox(height: compact ? 18 : 24),

            // Diagnostic Telemetry Pill
            if (errorCode != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.danger.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
                ),
                child: Text(
                  errorCode!.toUpperCase(),
                  style: AppType.eyebrow(color: AppTheme.danger),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Error Title
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.shellText,
              ),
            ),
            const SizedBox(height: 10),

            // Explanatory Message
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTheme.shellMuted,
                  height: 1.5,
                ),
              ),
            ),
            SizedBox(height: compact ? 24 : 32),

            // Primary Retry Button with Haptic Impulse
            CyraButton.primary(
              label: retryLabel,
              isLoading: isRetrying,
              onPressed: () {
                HapticFeedback.mediumImpact();
                onRetry();
              },
            ),

            // Optional Secondary Offline / Dismiss Action
            if (secondaryLabel != null && onSecondaryAction != null) ...[
              const SizedBox(height: 12),
              CyraButton.ghost(
                label: secondaryLabel!,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onSecondaryAction!();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
```

---

### 4.3 `CyraProgress` Standardized Replacement for `CircularProgressIndicator`

Raw `CircularProgressIndicator` is **strictly forbidden** in user-facing views per `MASTER.md` Section 6. All loading instances must use one of the two certified patterns:

1. **`CyraProgress.spinner({Color? accent, double size = 36})`**:
   Renders an obsidian-ring track with a laser-cyan (`#39E9FF`) neon sweep and soft drop-glow filter.
2. **`CyraProgressBar({required double progress, String? label})`**:
   Linear HUD telemetry bar with glowing active head and smooth easing curve.
3. **`CyraCircularGauge({required double progress, required String valueText})`**:
   Athletic gauge displaying readiness, VO2 max, or battery percentage.

```dart
// Standard Usage Replacement:
// ❌ WRONG (Anti-Pattern):
Center(child: CircularProgressIndicator())

// ✅ CORRECT (Cyber-Athletics Luxury Standard):
Center(
  child: CyraProgress.spinner(
    accent: AppTheme.accentTraining,
    label: 'SYNCHRONIZING TELEMETRY...',
  ),
)
```

---

### 4.4 `CyraSkeleton` Suite Specifications

Whenever a list, card, or screen content is fetching asynchronously, engineers must render a `CyraSkeleton` structure that mirrors the final layout to prevent **Cumulative Layout Shift (CLS)**:

| Widget Name | Target Screen Component | Behavior |
|---|---|---|
| `CyraSkeleton` | Micro-elements, badges, chips | Shimmer box with 1400ms sweep period (`#070B19` to `#1E293B`). |
| `CyraSkeletonCard` | Activity list tiles, challenges | Frosted card with leading avatar and 2-3 text shimmer bars. |
| `CyraSkeletonList` | Today feed, training logs, social feed | Full-page vertical list of 4-6 skeleton cards. |
| `CyraSkeletonMetricGrid` | Today readiness, stats, personal bests | 2x2 grid of metric cards with placeholder digits. |
| `CyraSkeletonMapOverlay` | Map view, radar turf conquest | Semi-transparent HUD overlay while map tiles rasterize. |

---

## 5. English-First Copywriting & Localization Matrix

All state strings must follow the **English-First Mandate**: the English key is the canonical primary text. Strings must never be hardcoded into UI files.

### 5.1 Voice and Tone Guidelines

- **Zero Guilt (Empty States):** Never shame the athlete for an empty log or missed session. Frame empty days as "Optimal Recovery" or "Lanes Clear For Ignition".
- **Deterministic & Calm (Error States):** State the exact condition without panic. Avoid vague errors ("Something went wrong"). Instead use: "Satellite telemetry lost. Step under open sky and retry."
- **Action-Oriented CTAs:** Every state must offer a single unambiguous next step: `Log First Workout`, `Claim Sector`, `Retry Uplink`, `Enable Bluetooth`.

### 5.2 Canonical Copywriting Matrix

| State Identifier | Canonical English Title | Canonical English Message | Primary CTA (EN) | Czech Translation (`app_cs.arb`) |
|---|---|---|---|---|
| `today_schedule_empty` | **Schedule Clear // Rest Mode** | Your training ledger is clear today. Rest, recover, or initiate an ad-hoc session. | **Start Quick Workout** | **Rozvrh volný // Režim regenerace**<br>Dnes nemáte naplánovaný žádný trénink. Odpočívejte nebo spusťte rychlou aktivitu. CTA: Spustit rychlý trénink |
| `training_log_empty` | **Track Lanes Clear // Ready** | No recorded workouts found. Strap on your spikes and log your first track split. | **Record New Session** | **Dráha je volná // Připraveno**<br>Zatím žádné zaznamenané tréninky. Zapište svůj první mezičas. CTA: Zaznamenat nový trénink |
| `map_conquest_empty` | **Sector Map Dormant** | No territorial sectors claimed in this quadrant. Step outside to capture turf. | **Scan Nearby Tracks** | **Sektorová mapa neaktivní**<br>V tomto kvadrantu zatím nemáte obsazené žádné sektory. CTA: Skenovat okolní dráhy |
| `stats_analytics_empty` | **Telemetry Matrix Calibrating** | Biomechanical metrics unlock after your first logged session. | **Explore Benchmark Standards** | **Telemetrická matice se kalibruje**<br>Biomechanické ukazatele se odemknou po prvním tréninku. CTA: Prozkoumat standardy |
| `social_leaderboard_empty` | **Podium Uncontested** | No competitors match your filter. Be the first athlete to set the standard pace. | **Post Challenge Split** | **Stupně vítězů jsou prázdné**<br>Žádní závodníci neodpovídají filtru. Buďte první na čele. CTA: Zveřejnit mezičas |
| `error_network_offline` | **Uplink Offline // Vault Active** | Server communication interrupted. Offline telemetry is active and locally protected. | **Retry Connection** | **Uplink offline // Lokální trezor aktivní**<br>Spojení se serverem přerušeno. Data se ukládají lokálně. CTA: Zkusit znovu |
| `error_gps_signal` | **GPS Telemetry Lost** | Satellite positioning degraded or location permission disabled. | **Calibrate GPS / Retry** | **GPS signál ztracen**<br>Satelitní zaměření nedostupné nebo chybí oprávnění. CTA: Kalibrovat GPS / Zkusit |
| `error_hardware_sensor` | **Sensor Telemetry Disconnected** | Heart rate monitor or stride pod link dropped. Check Bluetooth pairing. | **Re-scan BLE Sensors** | **Senzor odpojen**<br>Spojení s hrudním pásem nebo snímačem přerušeno. CTA: Znovu vyhledat senzory |
| `error_generic_failure` | **System Telemetry Interrupted** | An unexpected error prevented state sync. Diagnostic code recorded. | **Retry Synchronization** | **Systémová chyba telemetrie**<br>Došlo k neočekávané chybě synchronizace. CTA: Znovu synchronizovat |

---

## 6. Comprehensive Screen-by-Screen Remediation Matrix

This matrix maps all **36 screens** audited in `docs/DESIGN_IMPLEMENTATION_AUDIT.md` directly to their required state handlers:

### 6.1 Priority P0: Critical User Journey (7 Screens)

| # | Screen File | Raw `Indicator` Remediation | Required `CyraEmptyState` | Required `CyraErrorState` |
|---|---|---|---|---|
| 01 | `lib/screens/today_screen.dart` | Replace line 1135 with `CyraSkeletonMetricGrid()` | `variant: todaySchedule`<br>Asset: `empty_today_schedule.svg` | `variant: networkOffline`<br>Asset: `error_network_offline.svg`<br>Retry: `fetchTodayReadiness()` |
| 02 | `lib/screens/setup/welcome_onboarding_screen.dart` | Replace auth spinner with `CyraProgress.spinner()` | N/A (Onboarding flow) | `variant: genericFailure`<br>Retry: `initiateGuestSession()` |
| 03 | `lib/screens/training/training_session_detail_screen.dart` | Replace line 214 with `CyraSkeletonList()` | `variant: trainingLog`<br>When laps/splits are 0 | `variant: hardwareSensor`<br>When BLE stream drops |
| 04 | `lib/screens/wellness/gym_anatomy/gym_anatomy_screen.dart` | Replace 3D load spinner with `CyraSkeletonCard()` | `variant: statsAnalytics`<br>When no muscle fatigue logged | `variant: genericFailure`<br>Retry: `loadAnatomyMesh()` |
| 05 | `lib/screens/map/map_screen.dart` | Replace GPS lock spinner with `CyraSkeletonMapOverlay()` | `variant: mapConquest`<br>Asset: `empty_map_conquest.svg` | `variant: gpsSignal`<br>Asset: `error_gps_signal.svg`<br>Retry: `reacquireGpsFix()` |
| 06 | `lib/screens/social/social_screen.dart` | Replace feed spinner with `CyraSkeletonList()` | `variant: socialLeaderboard`<br>Asset: `empty_social_leaderboard.svg` | `variant: networkOffline`<br>Retry: `refreshSocialFeed()` |
| 07 | `lib/screens/profile/settings_screen.dart` | Replace sync spinner with `CyraProgress.spinner()` | N/A (Form / Preferences) | `variant: genericFailure`<br>When cloud backup fails |

---

### 6.2 Priority P1: Major Feature Hubs (15 Screens)

| # | Screen File | Raw `Indicator` Remediation | Required `CyraEmptyState` | Required `CyraErrorState` |
|---|---|---|---|---|
| 08 | `lib/screens/activity_screen.dart` | Replace with `CyraSkeletonList(count: 6)` | `variant: trainingLog` | `variant: networkOffline` |
| 09 | `lib/screens/training_screen.dart` | Replace with `CyraSkeletonCard()` | `variant: trainingLog` | `variant: networkOffline` |
| 10 | `lib/screens/command_deck/command_deck_screen.dart` | Replace with `CyraSkeletonMetricGrid()` | `variant: statsAnalytics` | `variant: networkOffline` |
| 11 | `lib/screens/wellness/wellness_screen.dart` | Replace with `CyraSkeletonMetricGrid()` | `variant: todaySchedule` (Recovery) | `variant: networkOffline` |
| 12 | `lib/screens/nutrition/nutrition_screen.dart` | Replace with `CyraSkeletonList()` | `variant: custom` (Meals empty) | `variant: networkOffline` |
| 13 | `lib/screens/game_mode/game_mode_screen.dart` | Replace with Unity Splash Loader | `variant: custom` (No quests) | `variant: genericFailure` |
| 14 | `lib/screens/social/feed_screen.dart` | Replace with `CyraSkeletonList()` | `variant: socialLeaderboard` | `variant: networkOffline` |
| 15 | `lib/screens/social/leaderboard_screen.dart` | Replace with `CyraSkeletonList()` | `variant: socialLeaderboard` | `variant: networkOffline` |
| 16 | `lib/screens/profile/personal_bests_screen.dart` | Replace with `CyraSkeletonList()` | `variant: statsAnalytics` | `variant: networkOffline` |
| 17 | `lib/screens/today/today_analytics_screen.dart` | Replace with `CyraSkeletonMetricGrid()` | `variant: statsAnalytics` | `variant: genericFailure` |
| 18 | `lib/screens/security/audit_logs_screen.dart` | Replace with `CyraSkeletonList()` | `variant: custom` (Log empty) | `variant: genericFailure` |
| 19 | `lib/screens/training/interval_builder_screen.dart` | Replace with `CyraProgress.spinner()` | `variant: custom` (No sets) | `variant: genericFailure` |
| 20 | `lib/screens/training/gps_tracking_screen.dart` | Replace with `CyraProgress.spinner()` | N/A (Live GPS workout) | `variant: gpsSignal` |
| 21 | `lib/screens/training/live_workout_screen.dart` | Replace with `CyraProgress.spinner()` | N/A (Active recording) | `variant: hardwareSensor` |
| 22 | `lib/screens/setup/discipline_selection_screen.dart`| Replace with `CyraSkeletonList()` | `variant: custom` (No filter matches) | `variant: networkOffline` |

---

### 6.3 Priority P2: Utility & Specialized Screens (14 Screens)

| # | Screen File | Raw `Indicator` Remediation | Required `CyraEmptyState` | Required `CyraErrorState` |
|---|---|---|---|---|
| 23 | `lib/screens/setup/account_setup_screen.dart` | Replace with `CyraProgress.spinner()` | N/A | `variant: networkOffline` |
| 24 | `lib/screens/setup/health_permission_screen.dart` | Replace with `CyraProgress.spinner()` | N/A | `variant: genericFailure` |
| 25 | `lib/screens/setup/cloud_sync_screen.dart` | Replace with `CyraProgress.spinner()` | N/A | `variant: networkOffline` |
| 26 | `lib/screens/news/news_feed_screen.dart` | Replace with `CyraSkeletonList()` | `variant: custom` (No news articles) | `variant: networkOffline` |
| 27 | `lib/screens/news/news_article_screen.dart` | Replace with `CyraSkeletonCard()` | N/A | `variant: networkOffline` |
| 28 | `lib/screens/nutrition/recipe_detail_screen.dart` | Replace with `CyraSkeletonCard()` | N/A | `variant: genericFailure` |
| 29 | `lib/screens/security/vault_security_screen.dart` | Replace with `CyraProgress.spinner()` | N/A | `variant: genericFailure` |
| 30 | `lib/screens/security/backup_restore_screen.dart` | Replace with `CyraProgress.spinner()` | `variant: custom` (No local backups) | `variant: genericFailure` |
| 31 | `lib/screens/profile/edit_profile_screen.dart` | Replace with `CyraProgress.spinner()` | N/A | `variant: networkOffline` |
| 32 | `lib/screens/profile/gear_locker_screen.dart` | Replace with `CyraSkeletonList()` | `variant: custom` (No gear added) | `variant: genericFailure` |
| 33 | `lib/screens/profile/badge_collection_screen.dart` | Replace with `CyraSkeletonMetricGrid()`| `variant: custom` (No medals yet) | `variant: genericFailure` |
| 34 | `lib/screens/social/club_detail_screen.dart` | Replace with `CyraSkeletonCard()` | `variant: custom` (No club events) | `variant: networkOffline` |
| 35 | `lib/screens/social/direct_message_screen.dart` | Replace with `CyraProgress.spinner()` | `variant: custom` (No chat history) | `variant: networkOffline` |
| 36 | `lib/screens/map/route_preview_screen.dart` | Replace with `CyraSkeletonMapOverlay()` | `variant: custom` (No GPX track) | `variant: gpsSignal` |

---

## 7. QA & Acceptance Checklist

Before any screen with updated states is promoted to production, QA engineers must verify:

- [ ] **No Raw CircularProgressIndicator:** Static check confirms 0 instances of un-styled `CircularProgressIndicator` across all 36 screens.
- [ ] **Vector Scalability:** All 9 SVG state illustrations scale smoothly across compact mobile (320dp width) through tablet layouts without clipping.
- [ ] **Retry Idempotency:** Tapping `Retry` in `CyraErrorState` triggers tactile haptic feedback (`HapticFeedback.mediumImpact()`) and sets `isRetrying: true` without crashing.
- [ ] **Offline Resilience:** Disconnecting device network triggers `error_network_offline.svg` and gracefully falls back to local cached SQLite data.
- [ ] **English-First Verification:** All state strings default to English when device locale is unsupported; Czech strings load seamlessly via `app_cs.arb`.
- [ ] **Contrast Verification:** All body and header text within state views meets WCAG 2.1 AA standard (> 4.5:1 against deep obsidian).
