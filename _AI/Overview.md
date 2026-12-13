# 📌 Project Overview & Architecture

## General Info
This is a Flutter application focused on athletics and sports training, featuring a premium sports career game integrated with Unity 3D runtime.

---

## 💾 Current State & Completed Work

The following modules have been successfully implemented:

### 1. Training Module
- `lib/models/training_session.dart` (Data model with GPS, HR/Pace zones)
- `lib/services/training/training_service.dart` (Local storage using SharedPreferences)
- `lib/screens/training/training_log_screen.dart` (List view of training sessions)
- `lib/screens/training/training_calendar_screen.dart` (Calendar grid view of training)
- `lib/screens/training/training_session_detail_screen.dart` (Session metrics and details view)
- `lib/screens/training/add_edit_training_session_screen.dart` (Add/edit form with ListWheelScrollView duration picker)
- **Zone Breakdown Model:**
  - `zone_data.dart` (ZoneTimeBlock, ZoneBreakdown, ZoneConfig with custom thresholds Z1-Z5)
  - Upgraded `ZoneVisualizer` (distribution bar, time list, donut chart)
  - `Split` and `SplitsData` models for Strava-style splits, TimeStatsCard, and Pace graph.
- **Training Graphs:**
  - `training_graphs.dart` (Pace & HR graphs plotted against distance, gradient fills, custom zone backgrounds)

### 📋 Training Plan System (Strava-Inspired)
- `lib/models/training_plan.dart` (TrainingType, PlannedWorkout, WeeklyPlan)
- `lib/services/training/training_plan_service.dart` (CRUD for weekly plans, 3-week adaptive coaching blueprints)
- `lib/screens/training/training_plan_screen.dart` (Weekly calendar, planned vs actual stats, athlete blueprint studio, diagnostics)
- **Coaching Domain:**
  - day plans, rich workouts, intensity distribution, fatigue, readiness, acute vs chronic load, goal pace, auto-replans.
  - Connected nutrition/hydration and Strava sync hooks to auto-replan.

### 📍 Map Section (GPS Routes)
- `lib/models/map_area.dart` (MapArea, GpsRoute, GeometryUtils, TrainingTypeColors)
- `lib/services/map_service.dart` (Route sync, area detection, convex hull polygon calculations)
- `lib/screens/map/map_screen.dart` (Full map view with flutter_map)
- **Features:** 3 tile styles (CartoDB, ESRI, OpenTopoMap), location search (OSM), closed loop detection, polyline color-coding.

### 🍎 Nutrition Module (Premium "Today's Meal" System)
- `lib/models/nutrition_models.dart` (Food, FoodEntry, NutritionGoal, UserNutritionProfile)
- `lib/services/nutrition/nutrition_service.dart` (CRUD and local storage)
- `lib/services/nutrition/food_api_service.dart` (OpenFoodFacts integration + 100-entry offline cache)
- `lib/services/nutrition/recommendation_service.dart` (Science-based intake formulas, Mifflin-St Jeor)
- **UI Components:** Macro rings, nutrition summary card (Yazio-inspired), barcode scanner (camera-based), and recommendation screens.

### 🔐 Supabase Auth & Cloud Backup
- Google-based Supabase authentication entry point in `SettingsScreen` (dependencies: `supabase_flutter`, `google_sign_in`).
- `SupabaseAuthService` & `SupabaseBackupService` snapshotting SharedPreferences into cloud on app lifecycle change.
- Batched sync with 3s debounce / 5m flush.

### 🏁 Personal Best Progression System
- `lib/services/personal_best_level_system.dart` (benchmark level tracking from Debut to World Class)
- `lib/widgets/personal_bests/personal_bests_progression_hub.dart` (WA performance scores, level ladders, prediction, story sharing card export).

### 🧩 Decomposed Dashboard Widgets (today_screen.dart)
- `lib/widgets/today/meaningful_streak_tile.dart` (Discipline, Protein, and Recovery progress visualizer)
- `lib/widgets/today/community_proof_widgets.dart` (Club rosters, cooperative challenges, activity feeds)
- `lib/widgets/today/today_story_card.dart` (Readiness overview and injury prevention workloads)
- `lib/widgets/today/coach_action_widgets.dart` (AI coach interactions, command dispatch, checklists)

### 🧩 Decomposed Rankings Widgets (rankings_screen.dart)
- `lib/widgets/rankings/game_world_vista_painter.dart` (Game world isometric painter and related configurations)

---

## 🏗️ Project Structure
```
lib/
├── main.dart              # Application entry point
├── models/                # Data models (athlete, training, map, nutrition, etc.)
├── screens/               # UI screens (today, training, rankings, profile, etc.)
├── widgets/               # Reusable widgets (cards, calendars, charts)
├── services/              # Business logic (setup, training, nutrition, map, etc.)
└── utils/                 # Shared helpers
```
