# 📜 History of Session Notes & Memory (April - May 2026)

This file contains the archived session notes from all previous developer sessions. It is stored here for historical reference and context search, but is excluded from the active workspace context to save tokens.

---

## 📝 Session Notes (2026-04-16)
- Reviewed existing codebase structure and implemented features
- Familiarized with training module, nutrition module, athlete exploration, and map functionality
- Identified remaining non-blocking issues: warnings, route recording UI integration, elevation calculation placeholder
- Prepared to assist with next steps: connecting to real athletic data API, implementing user authentication, enhancing training module with cloud sync, adding advanced analytics
- **Today's fixes (2026-04-16):**
  - Verified duration picker in add/edit training session already allows selection of all 60 minutes (0-59) - no change needed
  - Fixed heart rate zone overflow issue by shortening description strings in `_getHRZoneDescription()` to prevent UI overflow
- **Today's feature additions (2026-04-16):**
  - Created RankingsScreen basic implementation
  - Added Rankings section to bottom navigation between Nutrition and Profile
  - Updated MainShell to include RankingsScreen in the screens list
  - Added RankingsScreen import and bottom navigation item with leaderboard icon

---

## 📝 Session Notes (2026-05-10)
- Performance / thermal pass for Flutter + embedded Unity:
  - Unity world now pauses and unloads on dispose from Flutter (`UnityWorldScreen`) instead of keeping the player alive after leaving the screen.
  - Patched iOS Unity widget lifecycle so disposing the Flutter platform view pauses/unloads Unity instead of reattaching and resuming it with no visible screen.
  - Patched Android Unity widget options so `unloadOnDispose` is respected by the controller.
  - Added `MobilePerformanceGovernor` in Unity to cap mobile rendering to 30 FPS, drop background focus to 12 FPS, disable mobile shadows/AA, prevent background running, and use Android sustained performance mode.
  - Disabled idle camera orbit by default and avoided continuous camera transform work when there is no input.
  - Reduced decorative Unity overhead by removing colliders from runtime decoration primitives, throttling decorative motion updates, and disabling invisible mote animation.
  - MainShell and TrainingShell now mount only the active tab instead of keeping all opened heavy tabs active in an IndexedStack.
  - Second optimization pass:
    - Unity now adaptively drops to 20 FPS while idle, keeps 30 FPS during interaction/races, and caps active FPS further on low battery.
    - Map tile fade animations were disabled and optional cycling/hiking/CyclOSM overlays are off by default to avoid multiple simultaneous tile downloads/renders.
    - Map location tracking now uses medium accuracy and a wider distance filter; one-shot "go to my location" remains high accuracy.
    - Activity recording no longer keeps GPS active while paused, uses high accuracy instead of best-for-navigation, widens distance filters, and ignores very inaccurate points after recording starts.
    - Removed a no-op BackdropFilter from bottom navigation icons.
    - Supabase backup sync is batched more gently: default debounce is 3 seconds and periodic flush is 5 minutes instead of 45 seconds.
  - Third optimization pass:
    - Training Log no longer waits for Strava/network sync before rendering local activities; local sessions are shown first and visible-range Strava sync runs once per period in the background.
    - Training session JSON decoding moves to a background isolate when stored history is large, reducing UI-thread stalls on activity-heavy accounts.
    - First `getAllTrainingSessions()` no longer blocks on equipment repair/stat recalculation; that work is scheduled safely in the background with cache-version protection against stale writes.
    - Day/week/month training queries now use sorted date-range early exits instead of scanning all sessions unnecessarily.
    - File import and visible-range Strava imports now persist sessions in batches instead of repeatedly rewriting the full training history.
  - Fourth optimization pass:
    - App bootstrap now renders the main UI after locale loading; Supabase, auth deep-link handling, and AdMob initialization run afterward so cloud setup no longer blocks cold start.
    - Lifecycle cloud flushes are skipped until Supabase auth is actually ready, avoiding unnecessary sync work during startup.
    - Profile screen renders local profile/session/equipment data first and defers wellness snapshot/source/functional-age work until after the first frame.
    - Rankings/Game hub no longer blocks initial rendering on nutrition challenge counters; those stats refresh in the background and invalidate tab cache when ready.
    - Coach plan workspace loads independent local data in parallel, avoids duplicate weekly-plan reads for the current week, yields a frame before heavy plan construction, and ignores stale reload completions.
  - Fifth optimization pass:
    - App shell now renders immediately with the platform locale and updates from stored locale preferences in the background, removing the startup screen from the critical path.
    - Profile startup no longer waits for full training-history decoding before first paint; profile header/navigation render first, then activity-backed PB/equipment/zones and wellness load after the first frame.
    - Bottom navigation ignores taps on the already-active tab and skips the initial orientation platform-channel call, reducing avoidable rebuilds during normal use.
- Verification:
  - `flutter analyze` passed with no issues.
  - `flutter test` passed all tests.
  - Latest startup/smoothness verification: `dart analyze lib/main.dart lib/localization/app_locale_controller.dart lib/screens/main_shell.dart lib/screens/profile_screen.dart lib/screens/rankings_screen.dart lib/screens/training/training_plan_screen.dart` passed with no issues, and `flutter test --concurrency=1` passed all 23 tests.

---

## 📝 Session Notes (2026-05-21)
- Today / coach action layer:
  - Connected the existing `lib/services/training/coach_action_service.dart` into `lib/screens/today_screen.dart` so the Today Brief now includes real coach quick commands instead of only navigational insight cards.
  - Added direct actions for: `Adjust plan`, `Reduce intensity`, `Move workout`.
  - Verified regression coverage in `test/coach_action_service_test.dart` and `test/today_brief_service_test.dart`.

---

## 📝 Session Notes (2026-05-21)
- Added a stronger real-world-to-game bridge:
  - `lib/models/game_performance_bridge_models.dart`
  - `lib/services/game_mode/game_performance_bridge_service.dart`
- Integrated into `lib/screens/rankings_screen.dart` with a `Real World Bridge` card mapping training metrics to game multipliers.

---

## 📝 Session Notes (2026-05-21)
- Added the first dedicated `Event Hub` layer to the athletics home flow:
  - `lib/models/event_hub_models.dart`
  - `lib/services/event_hub_service.dart`
  - Bookmarked venues and followed athletes.

---

## 📝 Session Notes (2026-05-21)
- Upgraded `Creator mode` in Widget Studio from preset-only overview into a direct render/share workflow:
  - `lib/services/share/creator_surface_service.dart`
  - 9:16 layout presets for IG Stories, TikTok Verticals, and Community Proof cards.
  - Wrapped each canvas in a `RepaintBoundary` for PNG screenshot generation.

---

## 📝 Session Notes (2026-05-21)
- Deepened the social layer into `Club / Team mode` and `Community proof` system inside the game hub:
  - `lib/models/social_engagement_models.dart`
  - `lib/services/social/social_engagement_service.dart`
  - Club rosters, weekly battles, and custom mission forging.

---

## 📝 Session Notes (2026-05-21)
- Reworked the entry flow toward a clearer daily ritual focused on the `Today Brief`:
  - `lib/models/athlete_identity_profile.dart`
  - `lib/services/setup/athlete_identity_service.dart`
  - Welcome onboarding completed/incomplete tracking.
  - Shell simplified into three primary roots: `Today`, `Training`, and `More` for clean workspace launcher handoffs.

---

## 📝 Unity 3D Career Game Upgrade (2026-05-15)
- Continued the Unity athletics career-game implementation plan.
- Rendering / URP: URP quality assets (Battery, Balanced, High), visual tartan/grass/concrete materials procedurally set up.
- Game data / architecture:
  - ScriptableObject catalog definitions (Resources/RunCyraGameDataCatalog).
  - Career stats versioning (migration to save version 3).
  - Expanded campus zones to 10 nodes (Stadium, Lab, Shop, Museum, Gym, Recovery, Coach, Nutrition, Travel, Media).
- Race additions:
  - `RaceReplayRecorder` sampling coordinates every ~0.05s with playback ghost runner.
  - Weather effects (particles for rain, wet sheen shaders, cold breath, heat haze).
  - `RaceAudioService` (dynamic spatial loop for crowd size, wind noise, breathing fatigue).
  - URP Bloom, Vignette, and Color grading post-processing.

---

## 📝 Session Notes (2026-05-22) — Core Flutter Polish Pass
- Restructured `Today` around direct quick actions:
  - Hydration logging (`NutritionService.addHydration`).
  - Meet tracking in Event Hub.
  - Watchlist follows in Athletics.
  - In-place coach adjustments.
- Visual Unification Sweeps:
  - `Training Log` (glass modal, branded FAB, unified colors).
  - `Training Calendar` (glass card overview, white-on-dark insights).
  - `Nutrition Screen` (Yazio-style macro rings, dark glass fuel command card).
  - `Recovery Center` (glass volume cards, explanation cards).
  - `Athletics Home` (glass capsules, watchlist tokens, followed athlete lists).
  - `Game Mode Rivals / Stats / Challenges` (cinematic dark background, glass container headers, high-prestige badges).

---

## 📝 Unity Game Quality & Bug Fixes (Session Notes 2026-05-31)
- Grand total of 50+ distinct bugs fixed, 80+ gameplay improvements, and 35 non-meta C# files modified.
- **Middle-Distance Complete Support:**
  - Standardized 800m and 1500m specific daily challenges, pacing guides, and minute:second (m:ss.xx) timers.
  - Added world records (David Rudisha / Jarmila Kratochvílová 800m; Hicham El Guerrouj / Faith Kipyegon 1500m).
  - Implemented repetetive-stress injury models (shin splints / stress fractures).
- **Stat Fixes:**
  - Upgraded jumping physics to read live XP Speed & Strength instead of legacy static values.
  - Fixed 300H world records mapping and URP asset validation warnings.
  - Added opposing athlete gender/discipline alignment (ponytail/braid animations, and middle-distance specific body structures).
