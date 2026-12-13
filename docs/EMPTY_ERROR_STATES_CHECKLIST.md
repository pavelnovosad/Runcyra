# RunCyra Athletics – Empty, Error & Loading States Implementation Checklist
## 36-Screen Remediation Matrix & Engineering Verification Protocol

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** [`../design-system/runcyra-athletics/EMPTY_ERROR_STATES_KIT.md`](../design-system/runcyra-athletics/EMPTY_ERROR_STATES_KIT.md), [`DESIGN_IMPLEMENTATION_AUDIT.md`](DESIGN_IMPLEMENTATION_AUDIT.md)  
> **Target Scope:** 36 Primary Application Screens (`lib/screens/`)  
> **Audit Finding Remediation:** Resolves 23 unstyled `CircularProgressIndicator` instances, 32 missing empty states, and 36 missing error handlers.  
> **Status:** Ready for Engineering Implementation (Code in `lib/` to be updated by engineering team).  

---

## 1. Executive Implementation Summary

The static analysis in [`DESIGN_IMPLEMENTATION_AUDIT.md`](DESIGN_IMPLEMENTATION_AUDIT.md) identified that **100% of the 36 primary application screens** lack standardized empty or error state handling. Furthermore, **23 screens** use raw, unstyled `CircularProgressIndicator` widgets that clash with the Cyber-Athletics design language.

This document serves as the binding, screen-by-screen engineering checklist for replacing all unstyled loaders, integrating `CyraEmptyState`, and binding tactile `CyraErrorState` with retry callbacks across all 36 screens.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ 36-SCREEN STATES REMEDIATION COVERAGE                                       │
├──────────┬─────────────────────────────┬────────────────┬───────────────────┤
│ Priority │ Category                    │ Screen Count   │ Mandatory States  │
├──────────┼─────────────────────────────┼────────────────┼───────────────────┤
│ P0       │ Critical Core Journey       │ 7 Screens      │ Empty, Error, CLS │
│ P1       │ Major Hubs & Workflows      │ 15 Screens     │ Empty, Error, BLE │
│ P2       │ Sub-Screens & Utility Views │ 14 Screens     │ Empty, Error, Net │
├──────────┼─────────────────────────────┼────────────────┼───────────────────┤
│ TOTAL    │ Full App Footprint          │ 36 Screens     │ 100% Covered      │
└──────────┴─────────────────────────────┴────────────────┴───────────────────┘
```

---

## 2. Priority P0: Critical Core User Journey (7 Screens)

These screens form the core athletic funnel. Any raw spinner or silent failure directly degrades user trust.

---

### [ ] Screen 01: `TodayScreen`
- **File:** `lib/screens/today_screen.dart`
- **Current Defect:** Raw `CircularProgressIndicator` at line 1135. Silent failure on weather/readiness sync. No empty state for rest days.
- **Loading State:** Replace line 1135 with `CyraProgress.skeletonMetricGrid()`.
- **Empty State:**
  - **Condition:** No scheduled workouts for today (`scheduledSessions.isEmpty`).
  - **Component:** `CyraEmptyState(variant: CyraEmptyVariant.todaySchedule)`.
  - **Asset:** `brand/illustrations/states/empty_today_schedule.svg`.
  - **Title:** `today_schedule_empty` ("Schedule Clear // Rest Mode").
  - **Primary CTA:** `Start Quick Workout` $\rightarrow$ `Navigator.push(context, QuickWorkoutRoute())`.
- **Error State:**
  - **Condition:** Biometric readiness calculation or server sync fails.
  - **Component:** `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.
  - **Asset:** `brand/illustrations/states/error_network_offline.svg`.
  - **Error Code:** `ERR_READINESS_SYNC_503`.
  - **Retry Action:** `todayViewModel.refreshTodayReadiness()`.
- **Offline Fallback:** Render cached readiness from local SQLite `CyraVault` with persistent offline pill.

---

### [ ] Screen 02: `WelcomeOnboardingScreen`
- **File:** `lib/screens/setup/welcome_onboarding_screen.dart`
- **Current Defect:** Raw spinner during guest session initialization. Unhandled profile creation crash.
- **Loading State:** `CyraProgress.spinner(accent: AppTheme.accentTraining, label: 'INITIALIZING OLYMPIC PROFILE...')`.
- **Empty State:** N/A (Linear 4-step onboarding carousel).
- **Error State:**
  - **Condition:** Local storage initialization or anonymous authentication failure.
  - **Component:** `CyraErrorState(variant: CyraErrorVariant.genericFailure)`.
  - **Asset:** `brand/illustrations/states/error_generic_failure.svg`.
  - **Error Code:** `ERR_ONBOARDING_INIT_400`.
  - **Retry Action:** `onboardingController.retryInitialization()`.
- **Offline Fallback:** Onboarding proceeds 100% offline without requiring internet connectivity.

---

### [ ] Screen 03: `ActivityRecordingScreen`
- **File:** `lib/screens/training/activity_recording_screen.dart`
- **Current Defect:** Raw black screen during GPS acquisition. Unhandled satellite signal degradation.
- **Loading State:** Pulsing HUD satellite reticle with `CyraProgress.bar()` showing GPS lock strength (0–100%).
- **Empty State:** N/A (Active live workout session).
- **Error State:**
  - **Condition:** GPS fix lost during tracking or location permission revoked mid-run.
  - **Component:** `CyraErrorState(variant: CyraErrorVariant.gpsSignal, compact: true)`.
  - **Asset:** `brand/illustrations/states/error_gps_signal.svg`.
  - **Error Code:** `ERR_GPS_SIGNAL_LOST_408`.
  - **Retry Action:** `locationService.reacquireGpsFix()`.
- **Offline Fallback:** Buffer GPS breadcrumbs into local memory ring; flush to SQLite every 5 seconds.

---

### [ ] Screen 04: `TrainingShell`
- **File:** `lib/screens/training/training_shell.dart`
- **Current Defect:** Raw `Scaffold` at line 89. Blank tab views if recent session repository fails to initialize.
- **Loading State:** `CyraProgress.skeletonList(count: 4)` for sub-tab contents.
- **Empty State:**
  - **Condition:** Athlete has 0 lifetime recorded workouts.
  - **Component:** `CyraEmptyState(variant: CyraEmptyVariant.trainingLog)`.
  - **Asset:** `brand/illustrations/states/empty_training_log.svg`.
  - **Title:** `training_log_empty` ("Track Lanes Clear // Ready").
  - **Primary CTA:** `Record New Session` $\rightarrow$ launch activity recorder.
- **Error State:**
  - **Condition:** Local training SQLite database read error.
  - **Component:** `CyraErrorState(variant: CyraErrorVariant.genericFailure)`.
  - **Error Code:** `ERR_TRAINING_REPO_READ_500`.
  - **Retry Action:** `trainingRepository.reloadSessions()`.
- **Offline Fallback:** Always serve last synced local sessions.

---

### [ ] Screen 05: `NutritionScreen`
- **File:** `lib/screens/nutrition/nutrition_screen.dart`
- **Current Defect:** 2 raw Scaffolds (lines 1114, 1124). Missing empty meal state for clean days.
- **Loading State:** `CyraProgress.skeletonCard()` for macro rings and fuel breakdown.
- **Empty State:**
  - **Condition:** No meals logged for selected calendar date.
  - **Component:** `CyraEmptyState(variant: CyraEmptyVariant.custom)`.
  - **Title:** `nutrition_log_empty` ("Fueling Ledger Open").
  - **Message:** "Zero meals or hydration logged today. Fuel your engine for upcoming track demands."
  - **Primary CTA:** `Log Meal / Hydration` $\rightarrow$ open meal logging modal.
- **Error State:**
  - **Condition:** Micronutrient calculation engine failure.
  - **Component:** `CyraErrorState(variant: CyraErrorVariant.genericFailure)`.
  - **Error Code:** `ERR_METABOLIC_CALC_422`.
  - **Retry Action:** `nutritionService.recalculateMacros()`.
- **Offline Fallback:** Query local cached food nutrition database.

---

### [ ] Screen 06: `SettingsScreen`
- **File:** `lib/screens/profile/settings_screen.dart`
- **Current Defect:** 9 raw cards, 13 raw buttons. Missing error handler on cloud backup sync.
- **Loading State:** `CyraProgress.spinner(accent: AppTheme.accentTraining)` in modal dialog during sync.
- **Empty State:** N/A (Standard preferences form list).
- **Error State:**
  - **Condition:** Sovereign cloud backup export or encrypted restore fails.
  - **Component:** `CyraErrorState(variant: CyraErrorVariant.networkOffline, compact: true)`.
  - **Error Code:** `ERR_BACKUP_EXPORT_502`.
  - **Retry Action:** `backupService.retryEncryptedBackup()`.
- **Offline Fallback:** Enable local export to filesystem (`.runcyra` encrypted bundle).

---

### [ ] Screen 07: `ProfileScreen`
- **File:** `lib/screens/profile_screen.dart`
- **Current Defect:** Raw `CircularProgressIndicator` during biometric sync.
- **Loading State:** `CyraProgress.skeletonCard()` covering athlete stats header.
- **Empty State:**
  - **Condition:** Athlete has not logged personal bests in any of the 26 disciplines.
  - **Component:** `CyraEmptyState(variant: CyraEmptyVariant.statsAnalytics)`.
  - **Asset:** `brand/illustrations/states/empty_stats_analytics.svg`.
  - **Title:** `stats_analytics_empty` ("Telemetry Matrix Calibrating").
  - **Primary CTA:** `Explore Benchmark Standards`.
- **Error State:**
  - **Condition:** Biometric sync from HealthKit/Google Health Connect drops.
  - **Component:** `CyraErrorState(variant: CyraErrorVariant.hardwareSensor)`.
  - **Error Code:** `ERR_HEALTH_SYNC_403`.
  - **Retry Action:** `healthService.requestPermissionAndSync()`.
- **Offline Fallback:** Display stored offline profile metadata.

---

## 3. Priority P1: Major Feature Hubs & Workflows (15 Screens)

---

### [ ] Screen 08: `HomeScreen`
- **File:** `lib/screens/home_screen.dart`
- **Loading State:** `CyraProgress.skeletonMetricGrid()` for top metric cards.
- **Empty State:** `CyraEmptyState(variant: CyraEmptyVariant.todaySchedule)`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline, errorCode: 'ERR_HOME_SYNC_504')`, retry: `homeViewModel.refresh()`.

### [ ] Screen 09: `CommandDeckScreen`
- **File:** `lib/screens/command_deck_screen.dart`
- **Loading State:** Shimmering tile matrix using `CyraProgress.skeletonCard()`.
- **Empty State:** `CyraEmptyState(variant: CyraEmptyVariant.statsAnalytics)`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.genericFailure, errorCode: 'ERR_COMMAND_DECK_412')`.

### [ ] Screen 10: `TrainingPlanScreen`
- **File:** `lib/screens/training/training_plan_screen.dart`
- **Loading State:** `CyraProgress.skeletonList(count: 3)` for training microcycles.
- **Empty State:** `CyraEmptyState(variant: CyraEmptyVariant.trainingLog, title: 'No Adaptive Plan Active', primaryActionLabel: 'Create Training Plan')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.genericFailure, errorCode: 'ERR_PLAN_GEN_500')`.

### [ ] Screen 11: `TrainingCalendarScreen`
- **File:** `lib/screens/training/training_calendar_screen.dart`
- **Loading State:** Calendar month grid skeleton with pulsing date dots.
- **Empty State:** In bottom sheet: `CyraEmptyState(variant: CyraEmptyVariant.todaySchedule, title: 'No Sessions On This Date')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.genericFailure)`.

### [ ] Screen 12: `TrainingSessionDetailScreen`
- **File:** `lib/screens/training/training_session_detail_screen.dart`
- **Loading State:** `CyraProgress.skeletonCard()` for pace charts and telemetry map.
- **Empty State:** When 0 splits logged: `CyraEmptyState(variant: CyraEmptyVariant.trainingLog)`.
- **Error State:** Corrupted session stream: `CyraErrorState(variant: CyraErrorVariant.genericFailure, errorCode: 'ERR_SESSION_PARSE_422')`.

### [ ] Screen 13: `AddEditTrainingSessionScreen`
- **File:** `lib/screens/training/add_edit_training_session_screen.dart`
- **Loading State:** `CyraProgress.spinner(accent: AppTheme.accentTraining)` on save.
- **Empty State:** N/A (Data entry form).
- **Error State:** SQLite write failure: `CyraErrorState(variant: CyraErrorVariant.genericFailure, errorCode: 'ERR_DB_WRITE_DISK_FULL')`.

### [ ] Screen 14: `NutritionCommandCenterScreen`
- **File:** `lib/screens/nutrition/nutrition_command_center_screen.dart`
- **Loading State:** `CyraProgress.skeletonMetricGrid()` for metabolic indicators.
- **Empty State:** `CyraEmptyState(variant: CyraEmptyVariant.custom, title: 'Fueling Ledger Open')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline, errorCode: 'ERR_METABOLIC_FETCH_502')`.

### [ ] Screen 15: `ScientificLabsScreen`
- **File:** `lib/screens/wellness/scientific_labs_screen.dart`
- **Loading State:** Lab test card shimmer via `CyraProgress.skeletonCard()`.
- **Empty State:** When no lab panels exist: `CyraEmptyState(variant: CyraEmptyVariant.statsAnalytics, title: 'Biochemical Lab Clear')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.genericFailure, errorCode: 'ERR_LAB_BIOMARKER_404')`.

### [ ] Screen 16: `BiochemicalLabScreen`
- **File:** `lib/screens/wellness/biochemical_lab_screen.dart`
- **Loading State:** `CyraProgress.skeletonList(count: 5)` for blood markers.
- **Empty State:** `CyraEmptyState(variant: CyraEmptyVariant.statsAnalytics)`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.genericFailure)`.

### [ ] Screen 17: `RankingsScreen`
- **File:** `lib/screens/rankings_screen.dart`
- **Loading State:** Top list table shimmer via `CyraProgress.skeletonList(count: 8)`.
- **Empty State:** Zero athletes matching filter: `CyraEmptyState(variant: CyraEmptyVariant.socialLeaderboard, title: 'No Athletes In Filter', primaryActionLabel: 'Reset Filters')`.
- **Error State:** Scraper/API timeout: `CyraErrorState(variant: CyraErrorVariant.networkOffline, errorCode: 'ERR_WA_TOPLIST_TIMEOUT_504')`.

### [ ] Screen 18: `AthleticsLeaderboardScreen`
- **File:** `lib/screens/athletics_leaderboard_screen.dart`
- **Loading State:** Stepped podium and leaderboard list shimmer.
- **Empty State:** `CyraEmptyState(variant: CyraEmptyVariant.socialLeaderboard, title: 'Podium Uncontested')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.

### [ ] Screen 19: `MapScreen`
- **File:** `lib/screens/map/map_screen.dart`
- **Loading State:** `CyraProgress.skeletonMapOverlay()` while Mapbox vector tiles rasterize.
- **Empty State:** Sector turf view: `CyraEmptyState(variant: CyraEmptyVariant.mapConquest, asset: 'empty_map_conquest.svg')`.
- **Error State:** Permission revoked or satellite timeout: `CyraErrorState(variant: CyraErrorVariant.gpsSignal, errorCode: 'ERR_GPS_FIX_408')`.

### [ ] Screen 20: `CareerHubScreen`
- **File:** `lib/screens/game_mode/career_hub_screen.dart`
- **Loading State:** 3D Stadium asset loader with linear progress indicator.
- **Empty State:** Inactive campaign: `CyraEmptyState(variant: CyraEmptyVariant.custom, title: 'Olympic Career Dormant')`.
- **Error State:** Unity bridge connection failure: `CyraErrorState(variant: CyraErrorVariant.genericFailure, errorCode: 'ERR_UNITY_BRIDGE_INIT')`.

### [ ] Screen 21: `EquipmentShopScreen`
- **File:** `lib/screens/game_mode/equipment_shop_screen.dart`
- **Loading State:** 3x2 gear card grid shimmer.
- **Empty State:** Filtered out or inventory maxed: `CyraEmptyState(variant: CyraEmptyVariant.custom, title: 'Spikes Locker Full')`.
- **Error State:** Catalog fetch error: `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.

### [ ] Screen 22: `CharacterCreationScreen`
- **File:** `lib/screens/setup/character_creation_screen.dart`
- **Loading State:** Procedural athlete avatar mesh compiler spinner.
- **Empty State:** N/A (Interactive character configurator).
- **Error State:** Avatar generation crash: `CyraErrorState(variant: CyraErrorVariant.genericFailure, errorCode: 'ERR_AVATAR_MESH_GEN')`.

---

## 4. Priority P2: Utility & Supporting Views (14 Screens)

---

### [ ] Screen 23: `EventHubScreen`
- **File:** `lib/screens/event_hub_screen.dart`
- **Loading State:** `CyraProgress.skeletonList(count: 4)`.
- **Empty State:** When no upcoming meets match dates: `CyraEmptyState(variant: CyraEmptyVariant.custom, title: 'No Meets In Radius')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.

### [ ] Screen 24: `MeetRadarScreen`
- **File:** `lib/screens/meet_radar_screen.dart`
- **Loading State:** Sweeping radar beam placeholder with radial gradient.
- **Empty State:** Radius empty: `CyraEmptyState(variant: CyraEmptyVariant.mapConquest, title: 'No Track Meets In Radius', primaryActionLabel: 'Expand Search Radius')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.gpsSignal)`.

### [ ] Screen 25: `ZoneCalibrationScreen`
- **File:** `lib/screens/training/zone_calibration_screen.dart`
- **Loading State:** `CyraProgress.skeletonCard()`.
- **Empty State:** No historical max HR: `CyraEmptyState(variant: CyraEmptyVariant.statsAnalytics, title: 'Heart Rate Zones Uncalibrated')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.hardwareSensor)`.

### [ ] Screen 26: `BarcodeScannerScreen`
- **File:** `lib/screens/nutrition/barcode_scanner_screen.dart`
- **Loading State:** Scanning reticle laser sweep over camera preview.
- **Empty State:** N/A (Camera viewfinder).
- **Error State:** Barcode not found: `CyraErrorState(variant: CyraErrorVariant.genericFailure, title: 'Barcode Unrecognized', primaryActionLabel: 'Enter Manually')`.

### [ ] Screen 27: `CustomFoodScreen`
- **File:** `lib/screens/nutrition/custom_food_screen.dart`
- **Loading State:** `CyraProgress.skeletonList(count: 3)`.
- **Empty State:** Custom food database clear: `CyraEmptyState(variant: CyraEmptyVariant.custom, title: 'Custom Food Vault Empty')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.genericFailure)`.

### [ ] Screen 28: `RecipeHubScreen`
- **File:** `lib/screens/nutrition/recipe_hub_screen.dart`
- **Loading State:** 2-column recipe card shimmer.
- **Empty State:** Recipe search yields 0 dishes: `CyraEmptyState(variant: CyraEmptyVariant.custom, title: 'No Recipes Found', primaryActionLabel: 'Clear Search')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.

### [ ] Screen 29: `GlucoseCommandCenterScreen`
- **File:** `lib/screens/nutrition/glucose_command_center_screen.dart`
- **Loading State:** CGM telemetry oscilloscope shimmer.
- **Empty State:** Sensor unlinked: `CyraEmptyState(variant: CyraEmptyVariant.statsAnalytics, title: 'CGM Sensor Disconnected', primaryActionLabel: 'Pair CGM Sensor')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.hardwareSensor)`.

### [ ] Screen 30: `AthleticsWatchlistScreen`
- **File:** `lib/screens/athletics_watchlist_screen.dart`
- **Loading State:** `CyraProgress.skeletonList(count: 5)`.
- **Empty State:** Zero starred athletes: `CyraEmptyState(variant: CyraEmptyVariant.socialLeaderboard, title: 'Watchlist Radar Clear', primaryActionLabel: 'Search Athletes')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.

### [ ] Screen 31: `FantasyAthleticsScreen`
- **File:** `lib/screens/fantasy_athletics_screen.dart`
- **Loading State:** Roster grid shimmer with placeholder athlete cards.
- **Empty State:** Fantasy team not drafted: `CyraEmptyState(variant: CyraEmptyVariant.custom, title: 'Fantasy Team Roster Open', primaryActionLabel: 'Draft Team')`.
- **Error State:** Scoring gateway timeout: `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.

### [ ] Screen 32: `FeedScreen`
- **File:** `lib/screens/social/feed_screen.dart`
- **Loading State:** Social post cards shimmer with avatar and action bar.
- **Empty State:** Feed empty: `CyraEmptyState(variant: CyraEmptyVariant.socialLeaderboard, title: 'Club Activity Silent', primaryActionLabel: 'Share Workout Result')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline, errorCode: 'ERR_FEED_SYNC_504')`.

### [ ] Screen 33: `ShoewiseRoutePlannerScreen`
- **File:** `lib/screens/map/shoewise_route_planner_screen.dart`
- **Loading State:** `CyraProgress.spinner(accent: AppTheme.accentTraining, label: 'COMPUTING TERRAIN & SHOE PROFILE...')`.
- **Empty State:** Zero routes created: `CyraEmptyState(variant: CyraEmptyVariant.mapConquest, title: 'No Generated Routes', primaryActionLabel: 'Generate Route')`.
- **Error State:** Routing algorithm timeout: `CyraErrorState(variant: CyraErrorVariant.genericFailure, errorCode: 'ERR_ROUTE_CALC_408')`.

### [ ] Screen 34: `MeetLobbyScreen`
- **File:** `lib/screens/game_mode/meet_lobby_screen.dart`
- **Loading State:** Heat assignment table shimmer.
- **Empty State:** Zero competitors registered: `CyraEmptyState(variant: CyraEmptyVariant.socialLeaderboard, title: 'Heat Waiting For Athletes')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.

### [ ] Screen 35: `DailyChallengesScreen`
- **File:** `lib/screens/game_mode/daily_challenges_screen.dart`
- **Loading State:** `CyraProgress.skeletonList(count: 3)`.
- **Empty State:** All challenges cleared: `CyraEmptyState(variant: CyraEmptyVariant.statsAnalytics, title: 'Daily Challenges Conquered', primaryActionLabel: 'Review Season Progress')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.networkOffline)`.

### [ ] Screen 36: `AchievementsScreen`
- **File:** `lib/screens/game_mode/achievements_screen.dart`
- **Loading State:** 4x3 medal grid shimmer.
- **Empty State:** Zero unlocked trophies: `CyraEmptyState(variant: CyraEmptyVariant.socialLeaderboard, title: 'Zero Medals Claimed', primaryActionLabel: 'Start Career Trial')`.
- **Error State:** `CyraErrorState(variant: CyraErrorVariant.genericFailure)`.

---

## 5. Verification & Acceptance Protocol

For each screen migrated by engineering, the following 6-step QA checklist must be marked as passed:

1. [ ] **No CircularProgressIndicator:** Static audit verifies 0 occurrences of raw `CircularProgressIndicator` in the file.
2. [ ] **CyraScaffold Integration:** The screen is wrapped in canonical `CyraScaffold`.
3. [ ] **Empty State Verification:** Simulated empty dataset displays corresponding `CyraEmptyState` with functioning CTA button.
4. [ ] **Error State Verification:** Disconnecting network or mocking API rejection displays `CyraErrorState` with retry button.
5. [ ] **Tactile Haptics:** Tapping `Retry` triggers physical `HapticFeedback.mediumImpact()`.
6. [ ] **Language Switching:** Both English (default) and Czech (`app_cs.arb`) load without visual clipping or overflow.
