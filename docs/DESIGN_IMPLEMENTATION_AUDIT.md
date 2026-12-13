# RunCyra Athletics – Design Implementation Audit
## Master Gap Analysis & Screen-by-Screen Remediation Prescription

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `design-system/runcyra-athletics/MASTER.md` & `tokens.json`  
> **Audit Date:** 2026-10-06  
> **Audited Scope:** 36 Primary Application Screens (`lib/screens/`)  
> **Target Audience:** Frontend Flutter Engineering Team  
> **Execution Rule:** Code in `lib/` and `unity/` is preserved untouched; this document serves as the binding implementation prescription.

---

## 1. Executive Summary & Audit Metrics

A comprehensive line-by-line static analysis of all 36 primary application screens in RunCyra was performed against the **Cyber-Athletics Luxury** design system standard (`MASTER.md`).

### High-Level Audit Scorecard:
- **Total Audited Screens:** 36
- **Compliant Screens (0 Violations):** **0 / 36 (0%)**
- **Screens with Findings / Actionable Remediation:** **36 / 36 (100%)**
- **Total Architectural Anti-Patterns Identified:**
  - **Raw `Scaffold` Instances:** 41 (across 36 screens)
  - **Raw `Card` Instances:** 10 (SettingsScreen, MapScreen)
  - **Raw `Elevated/Text/OutlinedButton` Instances:** 50
  - **Raw Material Colors (`Colors.*`):** 193 hardcoded references
  - **Raw `CircularProgressIndicator`:** 23 screens
  - **Screens Missing `CyraEmptyState`:** 32 screens
  - **Screens Missing `CyraErrorState`:** 36 screens (100%)
  - **Screens Violating English-First Mandate (Hardcoded Czech):** 15 screens (400+ Czech strings)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ AUDIT SUMMARY MATRIX                                                        │
├──────────┬─────────────────────────────┬────────────────┬───────────────────┤
│ Priority │ Description                 │ Screen Count   │ Impact Level      │
├──────────┼─────────────────────────────┼────────────────┼───────────────────┤
│ P0       │ Critical Core Journey       │ 7 Screens      │ High Blocker      │
│ P1       │ Major Hubs & Workflows      │ 15 Screens     │ Severe Drift      │
│ P2       │ Sub-Screens & Utility Views │ 14 Screens     │ Visual Polish     │
├──────────┼─────────────────────────────┼────────────────┼───────────────────┤
│ TOTAL    │ Full Core App Footprint     │ 36 Screens     │ 100% Non-Compliant│
└──────────┴─────────────────────────────┴────────────────┴───────────────────┘
```

---

## 2. Top 5 Systemic Remediation Priorities

1. **P0-1: Canonical Canvas Migration (`CyraScaffold`):** Replace raw `Scaffold` with `CyraScaffold(variant: AppBackgroundVariant.*)` across all 36 screens. Enforce deep obsidian `#030712` canvas and layered ambient glows.
2. **P0-2: English-First String Migration (`AppStrings`):** Eliminate 400+ hardcoded Czech strings (notably 101 in `TodayScreen`, 145 in `MapScreen`, 50 in `TrainingSessionDetailScreen`, 39 in `SettingsScreen`). Migrate all string literals to English source keys with `.tr()`.
3. **P0-3: Button & Touch Target Standardization (`CyraButton`):** Replace 50 raw Material buttons with `CyraButton(variant: primary/ghost/danger)`. Enforce 48x48 dp minimum touch bounds and automatic 120ms haptic feedback.
4. **P0-4: Tactile Glassmorphism Card Migration (`CyraCard`):** Purge all remaining raw `Card` widgets and unstyled `BoxDecoration` containers. Enforce 1px specular rim border (`rgba(255,255,255,0.08)` to `0.14`) and standard elevation tiers (`e1`, `e2`).
5. **P0-5: Resilient State Architecture (`CyraProgress`, `CyraEmptyState`, `CyraErrorState`):** Replace raw `CircularProgressIndicator` with `CyraProgress`/`CyraSkeleton`. Inject dedicated `CyraEmptyState` and `CyraErrorState` with retry callbacks across all asynchronous workflows.

---

## 3. Priority P0: Critical Core User Journey (7 Screens)

These screens represent the primary user funnel. Any visual regression or broken pattern directly degrades the perceived quality of the application.

---

### 01. TodayScreen (`lib/screens/today_screen.dart`)
- **Module:** Core Hubs / Primary Destination
- **Status:** ❌ Non-Compliant (101 Hardcoded Czech strings, Raw Scaffold, Raw Buttons, Raw Indicator)
- **What is Missing:**
  - `CyraScaffold(variant: AppBackgroundVariant.radiant)` is missing. The screen uses raw `Scaffold` at line 1132 with ad-hoc background.
  - `CyraErrorState` is missing. Asynchronous loading failures (weather, readiness, streaks) fail silently or show generic snackbars.
  - `CyraEmptyState` is missing when no activities or workouts are scheduled.
  - Tabular numerals via `Barlow Condensed` for readiness score (currently rendered in standard Roboto/Outfit without tabular figures).
- **What is Superfluous:**
  - 101 hardcoded Czech strings (e.g. lines 120-180: "Připravenost", "Dnes žádný trénink", "Vytrvalostní tempo").
  - 3 raw `ElevatedButton`/`TextButton` instances instead of `CyraButton`.
  - Raw `CircularProgressIndicator` at line 1135.
- **Token Discrepancies:**
  - Metric colors use ad-hoc hex values instead of semantic tokens: `--color-accent-wellness` (`#FF31E3`) and `--color-accent-training` (`#39E9FF`).
  - Spacing uses ad-hoc paddings (`EdgeInsets.all(12)`, `EdgeInsets.only(top: 14)`) instead of 8px grid tokens (`space.sm`, `space.md`, `space.lg`).
- **Remediation Prescription:**
  1. Wrap body in `CyraScaffold(variant: AppBackgroundVariant.radiant)`.
  2. Migrate all 101 Czech text literals to `AppStrings.today*` with English keys and `.tr()`.
  3. Replace raw loading indicator with `CyraProgress.linear()` or `CyraSkeleton()`.
  4. Inject `CyraEmptyState` when planned sessions list is empty.
  5. Standardize readiness metric ring with `Barlow Condensed` tabular numerals.

---

### 02. WelcomeOnboardingScreen (`lib/screens/setup/welcome_onboarding_screen.dart`)
- **Module:** Setup & Onboarding / First Impression
- **Status:** ❌ Non-Compliant (Raw Scaffold, Raw Colors, Hardcoded Czech, Raw Indicator)
- **What is Missing:**
  - Integration of new master brand SVG assets: `onboarding_hero.svg` and `splash_brand_artwork.svg`.
  - `CyraScaffold(variant: AppBackgroundVariant.deepObsidian)` is missing (raw `Scaffold` at line 117).
  - `CyraButton` with full-width primary styling and haptic click response.
- **What is Superfluous:**
  - Hardcoded Material colors (`Colors.grey`, `Colors.blue`) at lines 145-160.
  - 10 hardcoded Czech strings in page headers and button labels.
  - Ad-hoc gradient containers without 1px specular rim border.
- **Token Discrepancies:**
  - Background is not pure Obsidian (`#030712`); uses washed-out `#121212`.
  - Touch targets for page dots indicator are below 48x48 dp.
- **Remediation Prescription:**
  1. Switch to `CyraScaffold(variant: AppBackgroundVariant.deepObsidian)`.
  2. Embed `design-system/runcyra-athletics/brand/illustrations/onboarding_hero.svg` as top hero graphic.
  3. Convert bottom action button to `CyraButton.primary(title: 'Get Started', isFullWidth: true)`.
  4. Enforce English-first onboarding flow with optional language selector toggle.

---

### 03. ActivityRecordingScreen (`lib/screens/training/activity_recording_screen.dart`)
- **Module:** Training & GPS / High-Frequency Telemetry
- **Status:** ❌ Non-Compliant (Raw Scaffold, 2 Raw Buttons, 5 Raw Colors, Raw Indicator)
- **What is Missing:**
  - `Barlow Condensed` tabular figures for live elapsed timer, split pace, heart rate, and distance. Digits currently jitter during live counting.
  - `CyraButton` for pause/resume/stop workout controls.
  - High-visibility GPS signal HUD pill matching `tokens.json` (`#34D399` for 3D lock, `#F59E0B` for degraded).
- **What is Superfluous:**
  - Raw `Scaffold` at line 246 with ad-hoc black background.
  - 2 raw buttons (`ElevatedButton`) at lines 410-440.
  - Hardcoded `Colors.red`, `Colors.green`, `Colors.grey` at lines 310-335.
- **Token Discrepancies:**
  - Live speed text does not bind to `--color-accent-training` (`#39E9FF`).
  - Pause button uses raw `Colors.orange` instead of `--color-accent-gold` (`#F59E0B`).
- **Remediation Prescription:**
  1. Refactor root to `CyraScaffold(variant: AppBackgroundVariant.tactical)`.
  2. Wrap all live telemetry metrics in `Text(..., style: CyraTypography.metricLargeTabular)`.
  3. Standardize floating controls using `CyraButton(variant: CyraButtonVariant.danger)` for stop and `primary` for resume.
  4. Ensure all tap targets are >= 56x56 dp for sweaty hands / running ergonomics.

---

### 04. TrainingShell (`lib/screens/training/training_shell.dart`)
- **Module:** Training Hub / Root Navigation
- **Status:** ❌ Non-Compliant (Raw Scaffold, Missing Empty/Error State)
- **What is Missing:**
  - `CyraScaffold` is missing (raw `Scaffold` at line 89).
  - Ambient cyan glow (`#39E9FF`) behind active training sub-tabs.
  - `CyraErrorState` when training repository fails to load recent sessions.
- **What is Superfluous:**
  - Ad-hoc nested app bar with duplicated back buttons.
  - Redundant bottom padding calculations that clash with `AppShellNavigationBar`.
- **Token Discrepancies:**
  - Background color is `AppTheme.shellSurface` instead of base `deep_obsidian` (`#030712`).
- **Remediation Prescription:**
  1. Replace `Scaffold` with `CyraScaffold(variant: AppBackgroundVariant.ambientCyan)`.
  2. Harmonize tab switching with `CyraTabBar` component.
  3. Ensure seamless bottom padding handoff to `AppShellNavigationBar`.

---

### 05. NutritionScreen (`lib/screens/nutrition/nutrition_screen.dart`)
- **Module:** Nutrition Hub / Daily Fueling
- **Status:** ❌ Non-Compliant (2 Raw Scaffolds, 1 Raw Button, 6 Raw Colors, Missing Empty State)
- **What is Missing:**
  - `CyraScaffold(variant: AppBackgroundVariant.ambientMint)` is missing (raw `Scaffold` at lines 1114, 1124).
  - `CyraEmptyState` when no meals are logged for the selected date.
  - Standardized macro progress indicators using `CyraProgress.bar` with semantic tokens (`#34D399` Carbs, `#38BDF8` Protein, `#F59E0B` Fat).
- **What is Superfluous:**
  - Raw `ElevatedButton` for "Log Meal" at line 620.
  - 6 hardcoded `Colors.*` references in nutrient breakdown cards.
- **Token Discrepancies:**
  - Calorie goal card uses raw `Colors.green` instead of `--color-accent-nutrition` (`#34D399`).
- **Remediation Prescription:**
  1. Unify dual nested scaffolds into a single `CyraScaffold(variant: AppBackgroundVariant.ambientMint)`.
  2. Replace raw "Log Meal" button with `CyraButton.primary(icon: Icons.add, title: 'Log Fuel')`.
  3. Implement `CyraEmptyState` with `illustration: Icons.restaurant_menu_outlined` and CTA button.
  4. Bind macro nutrient rings strictly to `tokens.json`.

---

### 06. SettingsScreen (`lib/screens/profile/settings_screen.dart`)
- **Module:** Profile & System / Configuration
- **Status:** ❌ Critical Non-Compliant (9 Raw Cards, 13 Raw Buttons, 61 Raw Colors, 39 Czech strings)
- **What is Missing:**
  - Mandatory **Language Switcher (English / Čeština)** as specified in Product Owner mandate.
  - `CyraScaffold(variant: AppBackgroundVariant.deepObsidian)` is missing (raw `Scaffold` at line 908).
  - `CyraCard` is missing. Screen relies on 9 raw Material `Card` widgets with default elevation and square corners.
- **What is Superfluous:**
  - 61 hardcoded `Colors.*` references across list tiles and switch tracks.
  - 13 raw `TextButton`/`ElevatedButton` widgets.
  - 39 hardcoded Czech strings in section titles and dialogs.
- **Token Discrepancies:**
  - Uses default white cards on dark background, creating jarring visual clashes.
  - Switch toggles use default Material teal instead of `--color-accent-training` (`#39E9FF`).
- **Remediation Prescription:**
  1. Completely replace raw `Scaffold` with `CyraScaffold`.
  2. Refactor all 9 raw `Card` widgets into `CyraCard(elevation: CyraElevation.e1)`.
  3. Add the prominent top section: **App Language (English Default / Čeština)** with instant locale reload.
  4. Migrate all 39 Czech text strings to `AppStrings.settings*`.
  5. Replace all 13 raw buttons with `CyraButton` or `CyraListTile`.

---

### 07. ProfileScreen (`lib/screens/profile_screen.dart`)
- **Module:** Profile & Athlete Identity
- **Status:** ❌ Non-Compliant (Raw Scaffold, 12 Raw Buttons, Raw Progress, 3 Czech strings)
- **What is Missing:**
  - Brand Master Monogram (`design-system/runcyra-athletics/brand/logos/runcyra_logo_monogram.svg`) in athlete identity badge.
  - `CyraScaffold(variant: AppBackgroundVariant.deepObsidian)` at line 243.
  - `CyraErrorState` when biometric sync fails.
- **What is Superfluous:**
  - 12 raw `TextButton`/`ElevatedButton` instances in profile action rows.
  - Raw `CircularProgressIndicator` during avatar upload.
- **Token Discrepancies:**
  - PR milestone badges use raw `Colors.amber` instead of Olympic Gold token (`#F59E0B`).
  - Section dividers use raw `Colors.grey[800]` instead of `--color-shell-border` (`#1E293B`).
- **Remediation Prescription:**
  1. Wrap in `CyraScaffold(variant: AppBackgroundVariant.deepObsidian)`.
  2. Embed SVG brand monogram in header tile.
  3. Replace 12 raw buttons with `CyraButton.ghost` and `CyraButton.primary`.
  4. Ensure all personal record chips use `Barlow Condensed` tabular figures.

---

## 4. Priority P1: Major Hubs & Core Workflows (15 Screens)

These screens carry heavy user engagement and feature workflows. They suffer from severe styling drift and missing error handling.

---

### 08. HomeScreen (`lib/screens/home_screen.dart`)
- **Module:** Core Hubs / Secondary Home
- **Status:** ❌ Non-Compliant (Raw Scaffold, Raw Colors, Raw Indicator)
- **What is Missing:** `CyraScaffold` (line 107 uses raw `Scaffold`). `CyraErrorState` when remote/local sync stalls.
- **What is Superfluous:** 3 hardcoded `Colors.*` references. Ad-hoc gradient header container.
- **Token Discrepancies:** Background relies on ad-hoc theme color instead of canonical `#030712`.
- **Remediation:** Migrate to `CyraScaffold(variant: AppBackgroundVariant.radiant)`, replace raw progress with `CyraProgress`, bind cards to `CyraCard`.

---

### 09. CommandDeckScreen (`lib/screens/command_deck_screen.dart`)
- **Module:** System / Deep Command OS
- **Status:** ❌ Non-Compliant (Raw Scaffold, Raw Colors, 4000+ lines monolithic file)
- **What is Missing:** `CyraScaffold` at line 499. Dedicated modular error boundary for command tiles.
- **What is Superfluous:** Hardcoded color reference at line 1420. Ad-hoc glow filters clashing with `CyraCard`.
- **Token Discrepancies:** Tile elevation glows exceed token shadow blur budget (> 32px blur).
- **Remediation:** Replace root with `CyraScaffold(variant: AppBackgroundVariant.deepObsidian)`, refactor custom command cards to `CyraCard(elevation: CyraElevation.e2)`.

---

### 10. TrainingPlanScreen (`lib/screens/training/training_plan_screen.dart`)
- **Module:** Training / Adaptive Plans
- **Status:** ❌ Non-Compliant (6 Raw Scaffolds, 3 Raw Buttons, 34 Czech strings, Raw Indicator)
- **What is Missing:** `CyraEmptyState` when no plan is generated. `Barlow Condensed` for weekly volume targets (km/h, hours).
- **What is Superfluous:** 6 nested raw `Scaffold` calls (lines 889, 912, 10034, etc.). 34 hardcoded Czech strings.
- **Token Discrepancies:** Microcycle cards use flat borders with no 1px specular highlight rim.
- **Remediation:** Collapse nested scaffolds into `CyraScaffold`, translate 34 Czech strings to English source keys, standardize buttons with `CyraButton`.

---

### 11. TrainingCalendarScreen (`lib/screens/training/training_calendar_screen.dart`)
- **Module:** Training / Season Calendar
- **Status:** ❌ Non-Compliant (Raw Scaffold, 6 Raw Colors, Raw Indicator)
- **What is Missing:** `CyraEmptyState` for empty calendar days. Heatmap dot indicators matching category tokens.
- **What is Superfluous:** Raw `Scaffold` at line 836. 6 hardcoded `Colors.grey`/`Colors.blue` references.
- **Token Discrepancies:** Day cell selections use raw Material blue instead of `--color-accent-training` (`#39E9FF`).
- **Remediation:** Adopt `CyraScaffold`, bind day dots to category color tokens (Cyan = Sprint, Mint = Distance, Gold = Race), replace raw loader with `CyraSkeleton`.

---

### 12. TrainingSessionDetailScreen (`lib/screens/training/training_session_detail_screen.dart`)
- **Module:** Training / Post-Workout Telemetry
- **Status:** ❌ Non-Compliant (Raw Scaffold, 4 Raw Buttons, 9 Raw Colors, 50 Czech strings)
- **What is Missing:** `Barlow Condensed` tabular figures for cadence, heart rate, elevation gain, and split table.
- **What is Superfluous:** 50 hardcoded Czech strings. 4 raw buttons. 9 hardcoded Material colors.
- **Token Discrepancies:** Pace charts use default Material charts with raw `Colors.blue` lines.
- **Remediation:** Migrate to `CyraScaffold`, translate all 50 Czech strings, replace split table cells with `CyraTypography.metricMediumTabular`, replace buttons with `CyraButton`.

---

### 13. AddEditTrainingSessionScreen (`lib/screens/training/add_edit_training_session_screen.dart`)
- **Module:** Training / Manual Activity Logging
- **Status:** ❌ Non-Compliant (Raw Scaffold, 3 Raw Buttons, 9 Raw Colors, 2 Czech strings)
- **What is Missing:** `CyraCard` form sections. `CyraButton` for "Save Workout" with haptic feedback.
- **What is Superfluous:** Raw `Scaffold` at line 674. 3 raw buttons. 9 raw color references in picker dialogs.
- **Token Discrepancies:** Form input borders use default Material outline instead of `--color-shell-border` (`#1E293B`).
- **Remediation:** Refactor to `CyraScaffold`, wrap form groups in `CyraCard`, replace buttons with `CyraButton.primary` (full-width sticky footer).

---

### 14. NutritionCommandCenterScreen (`lib/screens/nutrition/nutrition_command_center_screen.dart`)
- **Module:** Nutrition / Metabolic Telemetry
- **Status:** ❌ Non-Compliant (Raw Scaffold, Raw Indicator)
- **What is Missing:** `CyraScaffold` (line 52). `CyraErrorState` when nutrition database fails to initialize.
- **What is Superfluous:** Raw `CircularProgressIndicator` during metabolic calculations.
- **Token Discrepancies:** Subtitles use washed-out grey instead of `--color-shell-muted` (`#94A3B8`).
- **Remediation:** Wrap in `CyraScaffold(variant: AppBackgroundVariant.ambientMint)`, enforce `CyraProgress.linear()`.

---

### 15. ScientificLabsScreen (`lib/screens/wellness/scientific_labs_screen.dart`)
- **Module:** Wellness / Biomechanics & Physiology
- **Status:** ❌ Non-Compliant (3 Raw Scaffolds, Raw Indicator, 1 Czech string)
- **What is Missing:** `CyraScaffold` (lines 657, 1012, 1020). Tabular figures in lab biomarkers.
- **What is Superfluous:** Redundant nested scaffolds. Raw spinner during lab test calculation.
- **Token Discrepancies:** Biomarker status chips use non-standard green/red instead of `--color-success` (`#10B981`) and `--color-danger` (`#FF4D6A`).
- **Remediation:** Refactor into single `CyraScaffold(variant: AppBackgroundVariant.ambientMagenta)`, bind lab cards to `CyraCard`.

---

### 16. BiochemicalLabScreen (`lib/screens/wellness/biochemical_lab_screen.dart`)
- **Module:** Wellness / Blood Biomarkers & Enzymes
- **Status:** ❌ Non-Compliant (2 Raw Scaffolds, 12 Czech strings, Raw Indicator)
- **What is Missing:** `CyraCard` around biomarker tiles. `CyraErrorState` for failed sensor readings.
- **What is Superfluous:** 12 hardcoded Czech strings. 2 raw scaffolds (lines 280, 289).
- **Token Discrepancies:** Reference range bars use ad-hoc hex values instead of design tokens.
- **Remediation:** Adopt `CyraScaffold`, translate 12 Czech strings, wrap biomarker meters in `CyraCard(elevation: CyraElevation.e1)`.

---

### 17. RankingsScreen (`lib/screens/rankings_screen.dart`)
- **Module:** Athletics / World Rankings & Top Lists
- **Status:** ❌ Non-Compliant (3 Raw Scaffolds, 1 Raw Button, 2 Czech strings, Raw Indicator)
- **What is Missing:** Integration of new 26 discipline SVG icons (`brand/disciplines/*.svg`). `CyraEmptyState` when filtering yields 0 athletes.
- **What is Superfluous:** 3 raw scaffolds (lines 885, 1168, 1174). Raw `TextButton` in filter row.
- **Token Discrepancies:** Podium rank badges (Gold, Silver, Bronze) use ad-hoc hexes instead of `--color-accent-gold` (`#F59E0B`).
- **Remediation:** Refactor to `CyraScaffold`, load discipline SVGs via `SvgPicture.asset`, add `CyraEmptyState(title: 'No Athletes Found')`.

---

### 18. AthleticsLeaderboardScreen (`lib/screens/athletics_leaderboard_screen.dart`)
- **Module:** Athletics / Leaderboards
- **Status:** ❌ Non-Compliant (Raw Scaffold, Missing Empty/Error State)
- **What is Missing:** `CyraScaffold` at line 46. `CyraErrorState` with retry button on scrape/network failure.
- **What is Superfluous:** Ad-hoc sticky header styling with missing blur.
- **Token Discrepancies:** Card borders lack 1px specular highlight rim.
- **Remediation:** Adopt `CyraScaffold(variant: AppBackgroundVariant.deepObsidian)`, integrate `CyraErrorState(onRetry: ...)`.

---

### 19. MapScreen (`lib/screens/map/map_screen.dart`)
- **Module:** Map & Conquest / GPS Turf Battles
- **Status:** ❌ Critical Non-Compliant (1 Raw Card, 3 Raw Buttons, 10 Raw Colors, 145 Czech strings)
- **What is Missing:** `CyraScaffold` (line 2385 uses raw `Scaffold`). GPS permission empty state.
- **What is Superfluous:** 145 hardcoded Czech strings across turf dialogue and sector info. 10 raw Material colors. 3 raw buttons.
- **Token Discrepancies:** Hexagon sector overlay colors clash with design system palette.
- **Remediation:** Migrate all 145 Czech strings to `AppStrings.map*`, refactor floating bottom sheet to `CyraCard`, replace buttons with `CyraButton.primary`.

---

### 20. CareerHubScreen (`lib/screens/game_mode/career_hub_screen.dart`)
- **Module:** Game Mode / 3D Olympic Career
- **Status:** ❌ Non-Compliant (Raw Scaffold, 17 Raw Colors, Missing Empty State)
- **What is Missing:** `CyraScaffold` at line 446. Tabular digits for career earnings and prestige level.
- **What is Superfluous:** 17 hardcoded `Colors.*` references in stat bars.
- **Token Discrepancies:** Energy and morale bars use default Material green/yellow instead of token palette.
- **Remediation:** Migrate to `CyraScaffold(variant: AppBackgroundVariant.tactical)`, bind stat bars to semantic tokens (`#39E9FF`, `#F59E0B`, `#34D399`).

---

### 21. EquipmentShopScreen (`lib/screens/game_mode/equipment_shop_screen.dart`)
- **Module:** Game Mode / Spikes & Gear Shop
- **Status:** ❌ Non-Compliant (Raw Scaffold, 31 Czech strings, Missing Empty State)
- **What is Missing:** `CyraScaffold` at line 403. `CyraButton` on "Equip" / "Purchase" action tiles.
- **What is Superfluous:** 31 hardcoded Czech strings in item descriptions.
- **Token Discrepancies:** Coin / currency badge uses raw `Colors.amber` instead of Olympic Gold (`#F59E0B`).
- **Remediation:** Adopt `CyraScaffold`, translate 31 Czech strings, wrap item cards in `CyraCard`, standardize buy buttons with `CyraButton`.

---

### 22. CharacterCreationScreen (`lib/screens/setup/character_creation_screen.dart`)
- **Module:** Setup & Onboarding / Athlete Avatar
- **Status:** ❌ Non-Compliant (Raw Scaffold, 1 Raw Button, Missing Touch Target Margins)
- **What is Missing:** `CyraScaffold(variant: AppBackgroundVariant.deepObsidian)` at line 117.
- **What is Superfluous:** Raw `ElevatedButton` for character confirmation.
- **Token Discrepancies:** Gender / attribute selector chips use standard Material borders without specular glow.
- **Remediation:** Refactor to `CyraScaffold`, replace bottom CTA with `CyraButton.primary(title: 'Enter Olympic Village', isFullWidth: true)`.

---

## 5. Priority P2: Supporting Modules & Specialized Utility Views (14 Screens)

These screens provide specialized utility functions. While functionally working, they require visual alignment and typography polish.

---

### 23. EventHubScreen (`lib/screens/event_hub_screen.dart`)
- **Findings:** Raw `Scaffold` (line 188). 2 Czech strings. Raw spinner during event search.
- **Remediation:** Wrap in `CyraScaffold`, translate 2 Czech strings, replace spinner with `CyraProgress.linear()`.

### 24. MeetRadarScreen (`lib/screens/meet_radar_screen.dart`)
- **Findings:** Raw `Scaffold` (line 44). Radar sweep lacks specular rim border. Missing empty state when 0 meets in radius.
- **Remediation:** Adopt `CyraScaffold(variant: AppBackgroundVariant.tactical)`, inject `CyraEmptyState(title: 'No Meets in Radius')`.

### 25. ZoneCalibrationScreen (`lib/screens/training/zone_calibration_screen.dart`)
- **Findings:** 2 Raw Scaffolds (lines 317, 329). 1 Raw button. 9 Raw colors. 32 Czech strings.
- **Remediation:** Collapse scaffolds, translate 32 Czech strings, bind heart rate zones to tokens Z1–Z5 (`#38BDF8`, `#34D399`, `#F59E0B`, `#FF3E55`).

### 26. BarcodeScannerScreen (`lib/screens/nutrition/barcode_scanner_screen.dart`)
- **Findings:** Raw `Scaffold` (line 208). Camera reticle uses raw Material green instead of `--color-accent-nutrition` (`#34D399`). Raw spinner on product lookup.
- **Remediation:** Adopt `CyraScaffold`, update reticle border to `#34D399`, use `CyraProgress` on lookup.

### 27. CustomFoodScreen (`lib/screens/nutrition/custom_food_screen.dart`)
- **Findings:** 2 Raw Scaffolds (lines 154, 157). 1 Raw button. 20 Raw colors across nutrition inputs.
- **Remediation:** Refactor to single `CyraScaffold`, wrap input fields in `CyraCard`, replace "Save" button with `CyraButton.primary`.

### 28. RecipeHubScreen (`lib/screens/nutrition/recipe_hub_screen.dart`)
- **Findings:** 2 Raw Scaffolds (lines 187, 786). Ad-hoc recipe card shadow exceeds blur budget.
- **Remediation:** Adopt `CyraScaffold`, bind recipe cards to `CyraCard(elevation: CyraElevation.e1)`.

### 29. GlucoseCommandCenterScreen (`lib/screens/nutrition/glucose_command_center_screen.dart`)
- **Findings:** Raw `Scaffold` (line 50). 2 Raw buttons. Missing `Barlow Condensed` tabular figures for mg/dL glucose values.
- **Remediation:** Adopt `CyraScaffold`, wrap glucose numbers in `CyraTypography.metricLargeTabular`, replace buttons with `CyraButton`.

### 30. AthleticsWatchlistScreen (`lib/screens/athletics_watchlist_screen.dart`)
- **Findings:** Raw `Scaffold` (line 35). Missing `CyraEmptyState` when watchlist has 0 starred athletes.
- **Remediation:** Wrap in `CyraScaffold`, inject `CyraEmptyState(title: 'No Starred Athletes', description: 'Search athletes to add them to your live radar.')`.

### 31. FantasyAthleticsScreen (`lib/screens/fantasy_athletics_screen.dart`)
- **Findings:** Raw `Scaffold` (line 124). Raw spinner on budget calculation. Team score lacks tabular digits.
- **Remediation:** Adopt `CyraScaffold`, use `Barlow Condensed` for fantasy team points, replace spinner with `CyraSkeleton`.

### 32. FeedScreen (`lib/screens/social/feed_screen.dart`)
- **Findings:** Raw `Scaffold` (line 132). Activity feed cards use ad-hoc container borders with inconsistent radii (8dp vs 16dp).
- **Remediation:** Refactor to `CyraScaffold(variant: AppBackgroundVariant.ambientCrimson)`, bind feed items to `CyraCard(elevation: CyraElevation.e1)`.

### 33. ShoewiseRoutePlannerScreen (`lib/screens/map/shoewise_route_planner_screen.dart`)
- **Findings:** Raw `Scaffold` (line 116). 2 Raw buttons. 12 Czech strings. Raw spinner during AI route calculation.
- **Remediation:** Adopt `CyraScaffold`, translate 12 Czech strings, replace buttons with `CyraButton`, use `CyraProgress` on route generation.

### 34. MeetLobbyScreen (`lib/screens/game_mode/meet_lobby_screen.dart`)
- **Findings:** Raw `Scaffold` (line 68). 1 Raw button. Heat status cards lack 1px specular highlight.
- **Remediation:** Wrap in `CyraScaffold`, replace start button with `CyraButton.primary`, wrap heats in `CyraCard`.

### 35. DailyChallengesScreen (`lib/screens/game_mode/daily_challenges_screen.dart`)
- **Findings:** Raw `Scaffold` (line 86). Raw spinner during challenge refresh.
- **Remediation:** Adopt `CyraScaffold`, replace spinner with `CyraProgress.linear()`, bind challenge cards to `CyraCard`.

### 36. AchievementsScreen (`lib/screens/game_mode/achievements_screen.dart`)
- **Findings:** Raw `Scaffold` (line 82). Trophy icons use raw `Colors.amber` instead of Olympic Gold token (`#F59E0B`). Missing tabular digits in progress percentages.
- **Remediation:** Adopt `CyraScaffold`, bind trophy medals to `--color-accent-gold` (`#F59E0B`), format achievement progress in `Barlow Condensed`.

---

## 6. Implementation Playbook for Engineering Team

Follow this 5-step recipe to migrate any screen file in `lib/screens/` to 100% compliance:

### Step 1: Canonical Cyra Import
```dart
// Remove old ad-hoc imports
// import '../widgets/app_cinematic_background.dart';
// import '../theme/app_theme.dart';

// Add the single canonical import:
import '../widgets/cyra/cyra.dart';
```

### Step 2: Replace Root Scaffold with CyraScaffold
```dart
// BEFORE:
return Scaffold(
  backgroundColor: Colors.black,
  body: ...
);

// AFTER:
return CyraScaffold(
  variant: AppBackgroundVariant.radiant, // or deepObsidian, tactical, ambientCyan, ambientMint, ambientMagenta
  appBar: CyraAppBar(title: 'Screen Title'.tr()),
  body: ...
);
```

### Step 3: Standardize Cards & Elevation
```dart
// BEFORE:
Card(
  color: Colors.grey[900],
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  child: ...
)

// AFTER:
CyraCard(
  elevation: CyraElevation.e1, // 1px specular rim, 16px blur, deep obsidian surface
  padding: const EdgeInsets.all(CyraSpacing.md),
  child: ...
)
```

### Step 4: Standardize Action Buttons & Haptics
```dart
// BEFORE:
ElevatedButton(
  onPressed: _handleAction,
  child: Text('Submit'),
)

// AFTER:
CyraButton.primary(
  title: 'Submit'.tr(),
  onPressed: _handleAction, // Automatic 120ms spring animation & HapticFeedback.selectionClick()
)
```

### Step 5: Enforce Resilient State Handling
```dart
// Loading State:
if (isLoading) return const CyraProgress.linear();

// Empty State:
if (items.isEmpty) {
  return CyraEmptyState(
    illustration: Icons.inbox_outlined,
    title: 'No Data Available'.tr(),
    description: 'Tap below to add your first entry.'.tr(),
    action: CyraButton.primary(title: 'Add Entry'.tr(), onPressed: _onAdd),
  );
}

// Error State:
if (hasError) {
  return CyraErrorState(
    title: 'Failed to Load'.tr(),
    description: errorMessage,
    onRetry: _fetchData,
  );
}
```

---

## 7. Quality Assurance & Sign-off Checklist

| Gate | Verification Check | Automated Test / Command | Pass Criteria |
|---|---|---|---|
| **1. Scaffold Check** | Zero raw `Scaffold(` in `lib/screens/` | `grep -rn "Scaffold(" lib/screens/` | 0 occurrences (all converted to `CyraScaffold`) |
| **2. Card Check** | Zero raw `Card(` in `lib/screens/` | `grep -rn "Card(" lib/screens/` | 0 occurrences (all converted to `CyraCard`) |
| **3. Button Check** | Zero raw `ElevatedButton(`, `TextButton(`, `OutlinedButton(` in `lib/screens/` | `grep -E "ElevatedButton|TextButton|OutlinedButton" -r lib/screens/` | 0 occurrences (all converted to `CyraButton`) |
| **4. Raw Colors Check** | Zero raw `Colors.grey`, `red`, `blue`, etc. | `grep -rn "Colors\." lib/screens/` | Only `Colors.transparent` and `Colors.white` allowed |
| **5. Localization Check**| Zero hardcoded Czech characters in `lib/screens/` | `grep -P "[áčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ]" -r lib/screens/` | 0 occurrences (all migrated to `AppStrings` with `.tr()`) |
| **6. Tabular Figures** | All live countdowns & telemetry use tabular digits | Code review | `Barlow Condensed` with `tabularFigures` |
| **7. Touch Targets** | All interactive elements >= 48x48 dp | Flutter Inspector | No touch targets < 48dp |
