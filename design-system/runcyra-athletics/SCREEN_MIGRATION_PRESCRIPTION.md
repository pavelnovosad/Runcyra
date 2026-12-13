# RunCyra – Master Screen Migration Prescription
## Unified Specification for "Cyber-Athletics Luxury" Standard

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `design-system/runcyra-athletics/MASTER.md` & `tokens.json`  
> **Target Scope:** 357 Screens in `lib/screens/`  
> **Execution Constraint:** Specification & audit only. Do NOT modify `lib/` or `unity/` directly in this phase.

---

## 1. Executive Summary & Diagnostic Audit

An automated and manual static-analysis audit of all 357 screen files in `lib/screens/` revealed widespread reliance on pre-v3.0.0 legacy patterns. While the unified `Cyra*` component library (`lib/widgets/cyra/cyra.dart`) was fully specified in mid-September 2026, screen adoption has lagged behind.

### Global Anti-Pattern Inventory

| Metric / Pattern Detected | Occurrences Across 357 Screens | Target Replacement |
|---|:---:|---|
| **Raw `Scaffold` / `AppSectionScaffold`** | **339** | `CyraScaffold(variant: AppBackgroundVariant.*)` |
| **Raw `Card`** | **348** | `CyraCard(elevation: CyraElevation.e1 / e2)` |
| **Raw Buttons (`Elevated/Text/OutlinedButton`)** | **653** | `CyraButton(variant: primary / ghost / danger)` |
| **Raw Material Colors (`Colors.grey`, `red`, etc.)** | **544** | `AppTheme.*` / `tokens.json` Semantic Tokens |
| **Raw Progress (`CircularProgressIndicator`)** | **184** | `CyraSkeleton` / `CyraProgress` |
| **Missing Haptic Touch Response** | **318 screens** | Auto-injected in `CyraButton` & `CyraCard` |
| **Inconsistent Typography Scale** | **280 screens** | Dual-Font pairing: `Outfit` (UI) + `Barlow Condensed` (Metrics) |

### Breakdown by Module Domain

```
Module Domain           Total Screens   Raw Scaffold   Raw Cards   Raw Buttons   Raw Colors
-------------------------------------------------------------------------------------------
Root / Core                   24              24           0           188            8
Training                      18              18           0            45           50
Nutrition                     11              10          12            19           81
Social                         8               8           0            26            2
Profile & Settings            73              73           9            38           72
Game Mode & 3D Hubs           35              28           2            47           30
Wellness & Science Labs       55              54           7           258           33
Security & Sovereign Telemetry 122           119         320           282          225
Command Deck                   5               0           0             0            1
Setup & Onboarding             2               2           0             6            3
Map & Route                    2               2           1            18            6
News                           2               1           0            11            0
-------------------------------------------------------------------------------------------
TOTAL                        357             339         348           653          544
```

---

## 2. Universal Transformation Recipes

Every screen migrating to the Cyber-Athletics Luxury standard must apply these 6 systematic transformations:

### Recipe 1: Unified Library Import
```dart
// ❌ REMOVE OLD AD-HOC IMPORTS:
// import '../widgets/app_cinematic_background.dart';
// import '../theme/app_theme.dart';

// ✅ REPLACE WITH THE SINGLE CANONICAL CYRA EXPORT:
import 'package:runcyra/widgets/cyra/cyra.dart';
```

### Recipe 2: Scaffold & Background Replacement
```dart
// ❌ LEGACY (Flat or hand-rolled AppSectionScaffold):
return Scaffold(
  backgroundColor: Colors.transparent,
  extendBodyBehindAppBar: true,
  appBar: AppBar(title: Text('Session Detail'), backgroundColor: Colors.transparent),
  body: AppCinematicBackground(variant: AppBackgroundVariant.training, child: ...),
);

// ✅ CYRA SPECIFICATION:
return CyraScaffold(
  variant: AppBackgroundVariant.training,
  title: 'Session Detail',
  actions: [/* header action pills */],
  body: ...,
);
```

### Recipe 3: Card Container & Elevation Replacement
```dart
// ❌ LEGACY:
Card(
  color: Color(0xFF1E293B),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  child: Padding(padding: EdgeInsets.all(16), child: ...),
)

// ✅ CYRA SPECIFICATION:
CyraCard(
  elevation: CyraElevation.e1, // e0 to e4 with specular rim border & ambient glow
  glow: AppTheme.cyanAccent,  // optional glow matching screen accent
  radius: 20,
  padding: const EdgeInsets.all(18),
  onTap: () { /* automatic 0.97 spring scale + selection click haptic */ },
  child: ...,
)
```

### Recipe 4: Interactive Button Replacement
```dart
// ❌ LEGACY:
ElevatedButton(
  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
  onPressed: _isLoading ? null : _save,
  child: _isLoading ? CircularProgressIndicator() : Text('Confirm'),
)

// ✅ CYRA SPECIFICATION:
CyraButton(
  label: 'Confirm',
  icon: Icons.check_circle_outline,
  variant: CyraButtonVariant.primary,
  accent: AppTheme.cyanAccent,
  loading: _isLoading,
  expand: true,
  onPressed: _save,
)
```

### Recipe 5: Loading State & Skeleton Screen
```dart
// ❌ LEGACY:
if (_isLoading) {
  return const Center(child: CircularProgressIndicator());
}

// ✅ CYRA SPECIFICATION (Zero layout shift):
if (_isLoading) {
  return const SafeArea(child: CyraSkeletonList(count: 5));
}
```

### Recipe 6: Dual-Font Athletic Typography Pairing
```dart
// ❌ LEGACY:
Text('4:12 min/km', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white))

// ✅ CYRA SPECIFICATION:
// Barlow Condensed for athletic counters, split times, wattage, pace, and ranks:
Text('4:12', style: AppTypography.metricLarge.copyWith(color: AppTheme.cyanAccent))
Text('/km', style: AppTypography.bodySmall.copyWith(color: AppTheme.textSecondary))
```

---

## 3. Module-by-Module Migration Prescriptions

---

### Module 1: Core & Shell Screens (24 Screens)
**Domain Accent:** Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`)  
**Priority:** P0 (Highest visibility, critical first impression)

| Screen File | Current Legacy Patterns | Prescription & Component Replacements | Priority |
|---|---|---|:---:|
| `today_screen.dart` | Raw `Scaffold`, hand-rolled ring painters, missing `CyraCard` wraps on daily tiles, ad-hoc button bars | Migrate root to `CyraScaffold(variant: AppBackgroundVariant.athletics)`. Replace Readiness and Streak cards with `CyraCard(elevation: e2)`. Use `CyraMetricPill` for delta indicators. Standardize 52px readiness counter to `AppTypography.metricHero`. | **P0** |
| `home_screen.dart` | Legacy navigation wrapper, raw scaffold, outdated tab highlights | Refactor tab container to `CyraScaffold` with floating blurred `_GlassAppBar`. Use `CyraBadge` for live workout beacons. | **P0** |
| `event_hub_screen.dart` | Hand-rolled discipline cards, raw `ElevatedButton`, raw colors | Replace discipline grid cards with `CyraCard(elevation: e2, glow: AppTheme.electricBlue)`. Replace "Enter Stadium" button with `CyraButton(variant: primary, expand: true)`. | **P0** |
| `race_companion_screen.dart` | Raw `Scaffold`, raw `Colors.green`/`Colors.red`, missing haptic pacing beats | Wrap in `CyraScaffold(variant: AppBackgroundVariant.race)`. Map pace deviation to `AppTheme.success` (ahead) and `AppTheme.danger` (behind). Integrate `HapticFeedback.lightImpact()` on pacing cadence. | **P0** |
| `season_journey_screen.dart` | Raw `Card`, plain progress bars | Replace milestone list with `CyraListTile` and `CyraProgress`. Use Gold accent (`#F59E0B`) for Olympic season trophies. | **P0** |
| `sitemap_explorer_screen.dart` | Raw `Scaffold`, un-themed list tiles | Standardize search header with `CyraInput` and modules with `CyraCard`. | **P1** |
| `athlete_academy_screen.dart` | Hand-rolled course cards, raw `ElevatedButton` | Migrate to `CyraCard(radius: 20)` with `CyraButton` course actions. | **P1** |
| `streak_meaning_screen.dart` | Raw colors, hand-rolled flame glow | Bind flame icon to `tokens.json` gold gradient. Use `CyraCard(glow: AppTheme.amberAccent)`. | **P1** |
| `shareable_athlete_cards_screen.dart` | Ad-hoc card decorations, raw export buttons | Ensure generated story cards follow 9:16 aspect ratio with specular borders and `tokens.json` gradients. | **P1** |
| `widget_studio_screen.dart` | Developer diagnostic screen | Keep simple, wrap with `CyraScaffold(variant: AppBackgroundVariant.command)`. | **P2** |

---

### Module 2: Training & Workouts (18 Screens)
**Domain Accent:** Laser Cyan (`#39E9FF`) with Pace Zone Multi-Spectrum  
**Priority:** P0

| Screen File | Current Legacy Patterns | Prescription & Component Replacements | Priority |
|---|---|---|:---:|
| `training_shell.dart` | Raw scaffold, custom tab controller without haptics | Migrate to `CyraScaffold(variant: AppBackgroundVariant.training)` with `CyraSegmentedControl` for top tabs. | **P0** |
| `training_log_screen.dart` | Raw `Scaffold`, hand-rolled calendar strip, raw `Card` items | Wrap workout history entries in `CyraListTile`. Replace month selector with specular date bar. | **P0** |
| `training_session_detail_screen.dart` | Raw `Card`, raw `ElevatedButton`, raw colors for HR zones | Refactor zone breakdown bars to `CyraProgress(accent: ...)`. Use `Barlow Condensed` for split tables. | **P0** |
| `activity_recording_screen.dart` | Raw scaffold, raw GPS pause/stop buttons | Replace HUD metrics with `Barlow Condensed` 52px counters. Action buttons: `CyraButton` primary (resume/start) & danger (stop). | **P0** |
| `training_plan_screen.dart` | Raw cards for weekly schedule | Replace workout day cards with `CyraCard(elevation: e1)`. Active day card gets cyan rim glow. | **P1** |
| `training_calendar_screen.dart` | Hand-rolled day grid, un-themed selection | Use `CyraCard` for calendar container with specular cell borders. | **P1** |
| `training_load_screen.dart` | Raw charts, raw colors | Use `CyraChart` with cyan and crimson gradient area fills. | **P1** |
| `zone_calibration_screen.dart` | 5 raw colors, raw sliders | Bind 5 zones to tokens (`#38BDF8`, `#34D399`, `#FBBF24`, `#FB923C`, `#FF3E55`). | **P1** |
| `cardio_drift_screen.dart` | Raw scaffold, raw text styles | Use `CyraScaffold(variant: AppBackgroundVariant.cardio)` and `CyraCard`. | **P2** |
| `chronic_load_screen.dart` | Raw scaffold, ad-hoc box decorations | Replace ACWR ratio gauge with glowing `CyraProgress` arc. | **P2** |
| `interactive_pacing_screen.dart` | Raw buttons, missing haptics | Use `CyraButton` with tactile click feedback for pacing adjustments. | **P2** |
| `race_predictor_screen.dart` | Raw cards, plain font for times | Format 5k/10k/Half/Marathon predictions in `Barlow Condensed` bold. | **P2** |
| `supercompensation_taper_screen.dart`| Raw scaffold | Wrap in `CyraScaffold(variant: AppBackgroundVariant.energy)`. | **P2** |
| `ai_autopilot_screen.dart` | Raw cards for suggestions | Use `CyraCard(glow: AppTheme.cyanAccent)` with `CyraButton` acceptance action. | **P2** |
| `ai_coach_chat_screen.dart` | Raw chat bubbles, raw text field | Chat bubbles in frosted obsidian glass. Input bar using `CyraInput`. | **P2** |
| `ar_spatial_co_runner_screen.dart` | HUD overlay using plain text | Overlay HUD using `CyraCard(elevation: e3)` with 0.85 opacity dark base. | **P2** |
| `sports_intelligence_reports_screen.dart` | Raw cards | Use `CyraCard` and `CyraSectionHeader`. | **P2** |
| `add_edit_training_session_screen.dart` | Raw `ElevatedButton`, form inputs | Form inputs converted to `CyraInput`; save action to `CyraButton`. | **P2** |

---

### Module 3: Nutrition & Fueling (11 Screens)
**Domain Accent:** Emerald Mint (`#34D399`) & Deep Bio-Green (`#10B981`)  
**Priority:** P1

| Screen File | Current Legacy Patterns | Prescription & Component Replacements | Priority |
|---|---|---|:---:|
| `nutrition_screen.dart` | Raw `Scaffold(appBar: AppBar(...))` (lines 1114, 1124), 12 raw cards, 81 raw color references | Complete refactor: Remove hand-rolled `AppBar` and wrap in `CyraScaffold(variant: AppBackgroundVariant.nutrition)`. Replace food items with `CyraListTile`. Replace macro headers with `CyraSectionHeader`. Replace all `Colors.green` with `AppTheme.emeraldAccent`. | **P1** |
| `recipe_hub_screen.dart` | Raw cards for meal tiles, raw search bar | Meal tiles become `CyraCard(elevation: e1, radius: 18)`. Search bar becomes `CyraInput`. | **P1** |
| `recipe_builder_screen.dart` | Raw form fields, raw `ElevatedButton` | Ingredients list in `CyraListTile`. Macro totals bar in `CyraCard`. Submit CTA via `CyraButton(variant: primary, accent: AppTheme.emeraldAccent)`. | **P1** |
| `barcode_scanner_screen.dart` | Raw overlay HUD, raw buttons | Viewfinder frame in glowing emerald specular border. Flash toggle via `CyraButton(variant: ghost)`. | **P1** |
| `add_food_screen.dart` | Raw cards, raw inputs | Refactor inputs to `CyraInput` and portion buttons to `CyraButton(compact: true)`. | **P1** |
| `glucose_command_center_screen.dart` | Raw charts, raw colors | CGM chart in `CyraCard` with emerald curve and amber spike thresholds. | **P1** |
| `nutrition_command_center_screen.dart` | Raw scaffold, ad-hoc buttons | Standardize onto `CyraScaffold` with `CyraCard` telemetry grid. | **P2** |
| `nutrition_tips_screen.dart` | Raw cards | Card items refactored to `CyraCard`. | **P2** |
| `recommendation_screen.dart` | Raw cards, raw buttons | Use `CyraCard` with `CyraBadge(accent: AppTheme.emeraldAccent)`. | **P2** |
| `custom_food_screen.dart` | Raw form fields | Use `CyraInput` and `CyraButton`. | **P2** |
| `nutrition_category_selector_screen.dart` | Raw list items | Convert to 2-column `CyraCard` grid. | **P2** |

---

### Module 4: Social & Syndicate (8 Screens)
**Domain Accent:** Neon Crimson (`#FF3E55`) & Electric Cyan (`#39E9FF`)  
**Priority:** P1

| Screen File | Current Legacy Patterns | Prescription & Component Replacements | Priority |
|---|---|---|:---:|
| `feed_screen.dart` | Raw scaffold, plain workout post containers, un-themed reaction buttons | Wrap in `CyraScaffold(variant: AppBackgroundVariant.social)`. Refactor activity items to `CyraCard(elevation: e1)`. Kudos/cheers action to `CyraButton(variant: ghost)`. | **P1** |
| `relay_race_screen.dart` | Raw scaffold, plain progress bars for baton legs | Baton handoff bar: 4-segment glowing `CyraProgress`. Runner stats in `Barlow Condensed`. | **P1** |
| `coop_raid_screen.dart` | Raw cards, raw buttons | Syndicate challenge card wrapped in `CyraCard(elevation: e3, glow: AppTheme.crimsonAccent)`. | **P1** |
| `team_roster_screen.dart` | Plain `ListTile` items, raw colors | Athlete cards in `CyraListTile` with squircle avatars and active status beacon. | **P1** |
| `weekly_aura_share_screen.dart` | Hand-rolled canvas, plain buttons | 9:16 export canvas styled with tokens obsidian radial background. Export button: `CyraButton(variant: primary)`. | **P1** |
| `activity_story_overlay_screen.dart` | Raw close button, plain text | Overlay HUD with `CyraButton` close and specular border tags. | **P2** |
| `combined_events_screen.dart` | Raw table styling | Decathlon/Heptathlon point table formatted with alternating row opacity and Barlow Condensed points. | **P2** |
| `futuristic_peer_activity_screen.dart` | Raw cards | Convert to `CyraCard` with live pacing delta badges. | **P2** |

---

### Module 5: Profile, System Settings & Biometric Vault (73 Screens)
**Domain Accent:** Obsidian Slate (`#0F172A`) & Cool Silver (`#CBD5E1`)  
**Priority:** P1 (Settings & Privacy), P2 (Deep Autopilot Command Screens)

| Screen File | Current Legacy Patterns | Prescription & Component Replacements | Priority |
|---|---|---|:---:|
| `settings_screen.dart` | `AppSectionScaffold` (line 908), 9 raw `Card`, 24 raw buttons, 61 raw colors (`Colors.grey`, `green`, `red`, etc.) | Complete architectural upgrade: Replace `AppSectionScaffold` with `CyraScaffold(variant: AppBackgroundVariant.profile)`. Group settings into 4 `CyraCard` sections (Sync Bridges, Audio/Haptic, Graphics/3D, Security/Data). Replace all 24 buttons with `CyraButton`. Replace `Colors.grey` with `#64748B` / `#94A3B8`. Replace switches with custom cyber switch. | **P0** |
| `profile_screen.dart` | Raw scaffold, raw cards, plain font for biometric stats | Migrate to `CyraScaffold`. Athlete identity card gets squircle avatar and `Barlow Condensed` career stats. | **P0** |
| `data_privacy_screen.dart` | Raw scaffold, plain text | Use `CyraScaffold` with prominent green cryptographic shield badge and `CyraCard` privacy guarantees. | **P0** |
| `health_records_vault_screen.dart` | Raw cards for medical records | Vault entries wrapped in `CyraCard(elevation: e2)`. AES status pill in `CyraBadge(accent: AppTheme.success)`. | **P1** |
| `system_health_screen.dart` | Raw diagnostics list | Diagnostics items wrapped in `CyraListTile` with status beacons. | **P1** |
| `sensor_unlock_hub_screen.dart` | Raw buttons for BLE pairing | BLE pairing cards refactored to `CyraCard` with live signal strength RSSI meter. | **P1** |
| `terms_of_service_screen.dart` | Raw scaffold, plain scrollable text | Wrap in `CyraScaffold` with frosted reader card. | **P2** |
| `analytics_dashboard_screen.dart` | Raw cards, raw charts | Analytics charts wrapped in `CyraCard` with `CyraChart`. | **P2** |
| *65 Autopilot / Command Screens* (`adaptive_alert_command_screen.dart`, `confidence_decay_radar_command_screen.dart`, `weekly_autopilot_command_screen.dart`, etc.) | Standardized legacy command center templates with raw `Scaffold`, raw cards and buttons | Batch refactoring to unified Command Subsystem Template: `CyraScaffold(variant: AppBackgroundVariant.command)` + `CyraCard(elevation: e1)` telemetry panels + `CyraButton` action docks. | **P2** |

---

### Module 6: Game Mode & 3D Athletics (35 Screens)
**Domain Accent:** Royal Blue (`#3778FF`), Olympic Gold (`#F59E0B`) & Laser Cyan (`#39E9FF`)  
**Priority:** P1 (Podiums & Event Hubs), P2 (Individual Disciplines)

| Screen File | Current Legacy Patterns | Prescription & Component Replacements | Priority |
|---|---|---|:---:|
| `athletics_leaderboard_screen.dart` | Raw scaffold, hand-rolled podium columns | Podium 1st/2nd/3rd cards refactored per `athletics.md`: 1st place gold halo (`#F59E0B`), 2nd place silver halo (`#CBD5E1`), 3rd place bronze halo (`#D97706`). Ranks in `Barlow Condensed` ExtraBold. | **P1** |
| `athletics_world_records_screen.dart`| Raw table, plain fonts | World Record cards styled with gold rim border and IAAF/World Athletics ratification badge. | **P1** |
| `career_hub_screen.dart` | Raw cards for career milestones | Career progress arc in `CyraProgress`. Trophies wrapped in `CyraCard(glow: AppTheme.amberAccent)`. | **P1** |
| `decathlon_hub_screen.dart` | Raw cards, plain points tally | 10-event grid in 2x5 `CyraCard` tiles with points counter in `Barlow Condensed`. | **P1** |
| `daily_challenges_screen.dart` | Raw cards, raw claim buttons | Challenge cards wrapped in `CyraCard`; claim button in `CyraButton(variant: primary)`. | **P1** |
| `equipment_shop_screen.dart` / `athletic_boutique_shop_screen.dart` | Raw cards for items, raw purchase buttons | Gear showcase cards with 3D shadow filter and `CyraButton` purchase CTA. | **P2** |
| *26 Olympic Discipline Simulation Screens* (`sprint_100m_screen.dart`, `pole_vault_screen.dart`, `high_jump_screen.dart`, `javelin_throw_screen.dart`, etc.) | HUD overlays directly over Unity canvas using ad-hoc text styles and buttons | Standardize simulation HUD overlays: semi-transparent obsidian pill docks (`rgba(3, 7, 18, 0.85)`), 1px specular rim, telemetry numbers in `Barlow Condensed` with tabular figures to eliminate jitter during live counting. | **P2** |

---

### Module 7: Wellness & Sports Science Labs (55 Screens)
**Domain Accent:** Electric Magenta (`#FF31E3`) & Healing Violet (`#8B5CF6`)  
**Priority:** P1 (Core Labs & Anatomy), P2 (Deep Biometric Simulators)

| Screen File | Current Legacy Patterns | Prescription & Component Replacements | Priority |
|---|---|---|:---:|
| `scientific_labs_screen.dart` | Raw scaffold, 12 raw lab cards, raw buttons | Migrate to `CyraScaffold(variant: AppBackgroundVariant.wellness)`. Lab tiles refactored to `CyraCard(elevation: e2, glow: AppTheme.magentaAccent)`. | **P1** |
| `gym_anatomy_atlas_screen.dart` | Hand-rolled 3D overlay containers, plain muscle strain labels | Atlas viewport card with magenta rim glow. Muscle callouts wrapped in floating `CyraMetricPill`. | **P1** |
| `trauma_lab_3d_screen.dart` | Raw buttons, plain sliders | Recovery protocol sliders wrapped in `CyraCard` with magenta accent. Protocol trigger via `CyraButton(variant: primary)`. | **P1** |
| `cryo_thermal_recovery_screen.dart` | Raw temperature indicators, raw timer | Cryo temperature counter (-110°C) rendered in `Barlow Condensed` 52px with ice cyan glow. | **P1** |
| `hrv_breathing_screen.dart` | Custom animation without `AppMotion.adapt`, raw colors | Wrap breathing circle in `AppMotion.adapt`. Heart rate variability rMSSD curve in `CyraChart`. | **P1** |
| `vo2_max_estimator_screen.dart` | Raw cards, plain fonts | VO2 Max score card in `CyraCard(glow: AppTheme.magentaAccent)` with Barlow Condensed score. | **P1** |
| `cgm_glucose_screen.dart` | Raw charts, raw colors | Standardize onto `CyraScaffold` with `CyraCard`. | **P2** |
| `cellular_senescence_screen.dart` | Raw scaffold | Refactor to `CyraScaffold(variant: AppBackgroundVariant.biometric)`. | **P2** |
| *47 Specialized Biometric Lab Screens* (`epigenetic_transcriptome_screen.dart`, `biometric_resonance_core_screen.dart`, `mitochondrial_atp_synth_screen.dart`, etc.) | Standardized lab screens with raw `Scaffold`, raw cards, and 250+ raw buttons | Batch refactoring to unified Scientific Lab Template: `CyraScaffold(variant: AppBackgroundVariant.wellness)` + `CyraCard` biomarker panels + `CyraButton` protocol triggers. | **P2** |

---

### Module 8: Security & Sovereign Telemetry (122 Screens)
**Domain Accent:** Cyber Crimson (`#FF4D6A`) & Laser Cyan (`#38BDF8`)  
**Priority:** P3 (Mass technical subsystem screens)

| Screen Scope | Current Legacy Patterns | Prescription & Component Replacements | Priority |
|---|---|---|:---:|
| 122 `sovereign_*_screen.dart` files (`sovereign_100m_gcms_urine_screen.dart`, `sovereign_triplejump_s4_sweat_screen.dart`, `sovereign_polevault_mass_spec_screen.dart`, etc.) | 119 raw `Scaffold`, 320 raw `Card`, 282 raw buttons, 225 raw colors | **Batch Template Migration:** All 122 screens share an identical structural pattern (Header, Biomarker reading, Sensor telemetry, Cryptographic sign-off). Refactor the shared base scaffold or replace with `CyraScaffold(variant: AppBackgroundVariant.command)`, replace raw `Card` with `CyraCard(elevation: e1)`, replace raw `ElevatedButton` with `CyraButton(variant: primary/ghost)`. | **P3** |

---

### Module 9–12: Remaining Modules
- **Setup & Onboarding (2 screens):** `welcome_onboarding_screen.dart`, `character_creation_screen.dart` → **P0** (Critical first impression; follow `onboarding_setup.md`).
- **Map & Route (2 screens):** `map_screen.dart`, `shoewise_route_planner_screen.dart` → **P1** (Follow `map_conquest.md` with dark tiles and cyan route polylines).
- **News & Intelligence (2 screens):** `news_screen.dart`, `news_watchlist_screen.dart` → **P2** (Wrap articles in `CyraCard` with `CyraListTile`).
- **Command Deck (5 screens):** Already well-integrated with custom HUD painters; replace minor raw colors with semantic tokens → **P2**.

---

## 4. Prioritized Execution Roadmap for Implementation Teams

```
┌────────────────────────────────────────────────────────────────────────┐
│ PHASE 1: CORE FACADE & STORE EXPERIENCES (P0 - 15 screens)             │
│ • today_screen.dart, home_screen.dart, event_hub_screen.dart           │
│ • settings_screen.dart, profile_screen.dart, data_privacy_screen.dart  │
│ • welcome_onboarding_screen.dart, character_creation_screen.dart       │
│ • training_shell.dart, training_log_screen.dart, activity_rec_screen   │
│ Target: App Store screenshots & initial TestFlight testers             │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ PHASE 2: SECONDARY FUNCTIONAL HUBS (P1 - 32 screens)                   │
│ • nutrition_screen.dart, recipe_hub_screen.dart, barcode_scanner       │
│ • feed_screen.dart, relay_race_screen.dart, coop_raid_screen.dart      │
│ • scientific_labs_screen.dart, gym_anatomy_atlas_screen.dart           │
│ • athletics_leaderboard_screen.dart, map_screen.dart                   │
│ Target: Feature-complete beta build                                    │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ PHASE 3: SPECIALIZED 3D & BIOMETRIC LABS (P2 - 188 screens)            │
│ • 26 Olympic Discipline simulation HUD overlays                        │
│ • 50+ Specialized Sports Medicine & Trauma Labs                        │
│ • 70+ Autopilot decision and command screens                           │
│ Target: Production hardening & deep telemetry polish                   │
└───────────────────────────────────┬────────────────────────────────────┘
                                    │
┌───────────────────────────────────▼────────────────────────────────────┐
│ PHASE 4: SOVEREIGN TELEMETRY BATCH REFACTOR (P3 - 122 screens)         │
│ • Automated AST / regex refactor of 122 sovereign screens              │
│ Target: 100% codebase compliance & zero legacy pattern audit           │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 5. Automated CI Linter & Regression Prevention Rules

To ensure legacy patterns never re-enter `lib/screens/`, the following rules must be enforced in CI:

1. **Rule 1 (`no_raw_scaffold_in_screens`):** Fail if `Scaffold(` is instantiated directly inside any file under `lib/screens/` unless annotated with `@allowRawScaffold`. Require `CyraScaffold`.
2. **Rule 2 (`no_unthemed_material_colors`):** Regex check `Colors\.(grey|blue|green|red|amber|purple)` in `lib/screens/`. Require `AppTheme.*` or `AppElevation.*`.
3. **Rule 3 (`no_raw_cards`):** Forbid `Card(` in `lib/screens/`. Require `CyraCard(`.
4. **Rule 4 (`no_raw_buttons`):** Forbid `ElevatedButton`, `TextButton`, `OutlinedButton`. Require `CyraButton(`.
5. **Rule 5 (`no_unstyled_progress`):** Forbid standalone `CircularProgressIndicator`. Require `CyraSkeleton` or `CyraProgress`.
