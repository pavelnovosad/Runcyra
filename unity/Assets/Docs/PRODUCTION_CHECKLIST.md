# RunCyra Production Checklist

> Items 901–1000 of the RunCyra upgrade plan. Run this checklist before every release build. All sections must be fully checked before submitting to the App Store or Google Play. Sections marked "per build" must be re-verified every time a build is cut, not just at release.

---

## Smoke Tests (Per Build)

Run these manually or via Unity Test Runner on every build. A single failure blocks the build from going to QA.

### Scene Bootstrap
- [ ] Campus hub scene loads from a cold launch without throwing any null reference exceptions in the console
- [ ] All 10 campus zones are selectable within 3 seconds of the hub camera becoming active
- [ ] Hub ambient loop (audio bed) begins playing within 2 seconds of scene load

### Stadium Scene
- [ ] Stadium scene loads without null reference exceptions
- [ ] Track material is visible and calibrated (tartan hue correct, no missing material pink)
- [ ] Lane lines render without blown-out white at any time-of-day preset
- [ ] Floodlights activate when night-time preset is active

### Race Completion
- [ ] A 100m race starts, runs to completion, and produces a valid finish time without null refs
- [ ] Finish panel appears within 1 second of crossing the finish line
- [ ] Finish panel displays correct event name, place, finish time, and wind reading

### Replay
- [ ] Replay begins playing automatically after the finish panel is dismissed
- [ ] Scrub bar is visible and interactive
- [ ] Ghost PB silhouette appears when a prior PB exists in save data (set a known PB before testing)

### Save / Load Round-Trip
- [ ] Complete a race, return to hub, force-quit the app, relaunch, and confirm race result persists
- [ ] Career stat totals (races run, PRs, championship wins) match pre-quit values after reload
- [ ] raceHistoryV2 is not null and contains the most recent result

### HUD
- [ ] HUD overlay instantiates without null reference exceptions at race start
- [ ] Timer displays at 48px minimum font size on a 375×667 screen
- [ ] Wind reading appears in the broadcast panel within 1 second of race start
- [ ] HUD does not visually obstruct the player athlete's position during the race

### Weather Effects
- [ ] Rain weather preset spawns rain particle system without null ref
- [ ] Fog/overcast preset applies post-processing override without null ref
- [ ] Clear preset removes weather VFX cleanly (no orphaned particle systems)
- [ ] `IsTrackReadable()` returns true for all presets after they are applied

### Shop Overlay
- [ ] Shop overlay opens from hub without null reference exceptions
- [ ] Athlete preview is visible and rotating on the pedestal
- [ ] At least one item is displayed with name, rarity indicator, and equipped/unequipped state
- [ ] Purchase / equip button touch target is at least 88px tall

### Museum Overlay
- [ ] Museum overlay opens from hub without null reference exceptions
- [ ] Trophy case section renders (empty state is acceptable; no missing prefab errors)
- [ ] PR wall section renders with at least the current athlete's best times
- [ ] Achievement list renders without overflow or truncation on a 375px width screen

### Overlay Configuration
- [ ] Overlay background color is applied from RunCyraDesignSystem (no hardcoded hex in overlay code)
- [ ] Close button is reachable from the top of every overlay without scrolling
- [ ] Overlay dismiss returns to the correct prior context (hub, race select, etc.)

---

## Data Catalog Integrity Tests

Run these via Unity Test Runner (`EditMode`) before every release build. All assertions must pass.

### Asset Presence
- [ ] All discipline assets present: `FindDiscipline` returns non-null for 60m, 100m, 200m, 400m, 800m, 1500m, 110H, 400H
- [ ] All equipment assets present: catalog contains at least one item per equipment category (spikes, suit, accessory)
- [ ] All sponsor assets present: catalog contains all sponsors referenced in `CareerPhaseConfig`
- [ ] All weather assets present: Rain, Fog, Overcast, Clear, Windy presets all non-null
- [ ] All achievement assets present: every `AchievementId` enum value has a corresponding `AchievementSO`
- [ ] All opponent profiles present: every `OpponentId` referenced in meet data has a corresponding `OpponentProfileSO`
- [ ] All meet assets present: catalog contains all meets referenced in the season calendar
- [ ] All stadium tier assets present: Tier1Local, Tier2Regional, Tier3National, Tier4World configs all non-null
- [ ] All career phase assets present: Amateur, Pro, Elite, Legend phase configs all non-null
- [ ] All reward tables present: daily challenge, meet finish, championship win reward tables all non-null

### Lookup Correctness
- [ ] `FindDiscipline("60m")` returns non-null
- [ ] `FindDiscipline("100m")` returns non-null
- [ ] `FindDiscipline("200m")` returns non-null
- [ ] `FindDiscipline("400m")` returns non-null
- [ ] `FindDiscipline("800m")` returns non-null
- [ ] `FindDiscipline("1500m")` returns non-null
- [ ] `FindDiscipline("110H")` returns non-null
- [ ] `FindDiscipline("400H")` returns non-null
- [ ] `FindMeet("local_open_1")` returns non-null
- [ ] `FindMeet("regional_championship")` returns non-null
- [ ] `FindMeet("national_championship")` returns non-null
- [ ] `FindMeet("world_championship")` returns non-null
- [ ] No catalog lookup throws a `KeyNotFoundException` for any known ID

---

## Discipline-Specific Checklist

Verify every discipline individually. Each row below represents one discipline. Check all items for each.

### 60m
- [ ] Race starts from blocks without null refs
- [ ] No split timing (distance too short) — timer shows only finish time
- [ ] Finish triggers at 60m mark; result recorded
- [ ] Legality check: wind reading present, result flagged if wind > +2.0 m/s
- [ ] AI opponents placed in all assigned lanes at start
- [ ] Finish panel shows "60m" as event name

### 100m
- [ ] Race starts from blocks without null refs
- [ ] Split timing fires at 60m mark; split time displayed in HUD
- [ ] Finish triggers at 100m mark; result recorded
- [ ] Legality check: wind reading present, result flagged if wind > +2.0 m/s
- [ ] Reaction DQ triggers if reaction time < 0.100s
- [ ] AI opponents placed in all 8 lanes at start
- [ ] Finish panel shows "100m" as event name

### 200m
- [ ] Race starts from staggered blocks without null refs
- [ ] Split timing fires at 100m mark
- [ ] Finish triggers at 200m mark; result recorded
- [ ] Legality check: wind reading present, result flagged if wind > +2.0 m/s
- [ ] AI opponents placed in staggered positions
- [ ] Finish panel shows "200m" as event name

### 400m
- [ ] Race starts from staggered blocks without null refs
- [ ] Split timing fires at 200m and 300m marks
- [ ] Finish triggers at 400m mark; result recorded
- [ ] No wind legality (400m is not wind-affected); wind field absent or shows "—"
- [ ] AI opponents placed in staggered positions
- [ ] Finish panel shows "400m" as event name

### 800m
- [ ] Race starts from staggered positions without null refs
- [ ] Lap counter shows "Lap 1 / 2" and "Lap 2 / 2" correctly
- [ ] Split timing fires at 400m and 600m marks
- [ ] Finish triggers at 800m mark; result recorded
- [ ] No wind legality field displayed
- [ ] AI opponents placed correctly
- [ ] Finish panel shows "800m" as event name

### 1500m
- [ ] Race starts from waterfall start without null refs
- [ ] Lap counter shows laps 1 through 3.75 correctly (finish is on back straight)
- [ ] Split timing fires at 400m, 800m, and 1200m marks
- [ ] Finish triggers at 1500m mark; result recorded
- [ ] No wind legality field displayed
- [ ] AI opponents placed correctly
- [ ] Finish panel shows "1500m" as event name

### 110m Hurdles
- [ ] Race starts from blocks without null refs
- [ ] Hurdle clearance detection active for all 10 hurdles
- [ ] Stride pattern enforced: incorrect stride triggers stumble/penalty
- [ ] Knockdown penalty applied correctly
- [ ] Wind legality enforced: result flagged if wind > +2.0 m/s
- [ ] AI opponents placed in all assigned lanes
- [ ] Finish panel shows "110m Hurdles" as event name

### 400m Hurdles
- [ ] Race starts from staggered blocks without null refs
- [ ] Hurdle clearance detection active for all 10 hurdles around the track
- [ ] Knockdown penalty applied correctly
- [ ] No wind legality field (400H is not wind-affected)
- [ ] AI opponents placed in staggered positions
- [ ] Finish panel shows "400m Hurdles" as event name

---

## Scene-by-Scene Polish Checklist

### Campus Hub
- [ ] All 10 zones are present in the scene hierarchy (no missing GameObjects)
- [ ] All 10 zone selection bubbles are visible from the main camera at startup
- [ ] Camera framing: all zones are at least partially visible; none clipped at screen edge
- [ ] Lighting preset applies correctly: day, overcast, and evening presets tested
- [ ] NPC idle breathe loops are active (not frozen in T-pose)
- [ ] NPC ambient walk cycles are playing in appropriate zones
- [ ] Lighting poles cast shadows consistent with sun/moon direction

### Stadium
- [ ] Track material calibrated: tartan hue correct, lane line brightness within `IsTrackReadable()` tolerance
- [ ] Lane lines do not blow out (overexpose) under stadium floodlights at night preset
- [ ] Seating colors match the tier config (not default grey)
- [ ] Floodlights are active and casting light in the night preset
- [ ] Sponsor boards are visible and not clipping into geometry
- [ ] Crowd cards visible from race camera at all crowd density settings (0.25 through 1.0)

### Shop Overlay
- [ ] Athlete preview is rotating on the pedestal; rotation speed is comfortable
- [ ] Pedestal prop is visible below the athlete preview
- [ ] Item name is displayed in readable font (minimum 16px)
- [ ] Item rarity is indicated (color, label, or icon — not absent)
- [ ] Currently equipped item is labeled clearly (e.g., "Equipped" badge)
- [ ] All purchase / equip button touch targets are at least 88px tall

### Museum Overlay
- [ ] Trophy props are displayed for each championship win in save data
- [ ] PR wall is populated with at least one time per discipline that has been raced
- [ ] Achievement list is visible; completed achievements are distinct from locked ones
- [ ] Scroll is functional if content exceeds screen height; no content cut off without scroll

---

## Art Review Checklist

- [ ] All materials read their colors from RunCyraDesignSystem values — no hardcoded color hex values in any non-DesignSystem code path
- [ ] Emissive keyword enabled only on the approved emissive object list (LED ribbon, scoreboard, floodlight housing, sponsored signage) — no unapproved emissive materials
- [ ] No pure black (0, 0, 0) on any geometry surface — minimum shadow color is `DesignSystem.ShadowMin`
- [ ] No pure white (1, 1, 1) on any geometry surface — highlight cap is `DesignSystem.HighlightMax`
- [ ] Stadium tier configs applied: Tier1, Tier2, Tier3, Tier4 each show distinct seating color, facade material, and ribbon LED intensity
- [ ] Weather presets validated: all four presets pass `IsTrackReadable()` and `ValidateHUDReadability()` with no failures
- [ ] No pink/magenta missing-material placeholder visible in any scene at any camera angle
- [ ] URP shader graph materials: no legacy built-in shader assigned to any renderer
- [ ] LOD chain present on athlete mesh: LOD0 / LOD1 / LOD2 transitions smooth at test distances
- [ ] All texture compressions set per platform: ASTC for iOS, ETC2 for Android, no uncompressed at runtime

---

## Animation Review Checklist

- [ ] Idle breathe loop plays in hub when athlete is in resting state — no frozen T-pose
- [ ] "On your marks" pose activates when countdown begins: athlete settles into blocks
- [ ] "Set" pose activates on the set command: hips rise, weight forward
- [ ] Drive phase body angle is approximately 45° from vertical during the first 20m of a sprint
- [ ] Stride-linked foot strike VFX fires on the correct frame of the run cycle (within 1 frame of heel-down)
- [ ] Finish lean animation triggers at the finish line — not before, not after
- [ ] Victory pose plays on a race win — not on a non-winning finish
- [ ] Defeat / also-ran pose plays on non-winning finishes
- [ ] Hurdle clearance animation blends cleanly from run cycle at approach
- [ ] No mesh interpenetration visible at any keyframe of blocks start, hurdle, or finish lean

---

## UI Review Checklist

- [ ] All text elements pass 4.5:1 contrast ratio against their panel background colors (verify with a contrast tool)
- [ ] No text wraps unexpectedly at 375px screen width (minimum supported width)
- [ ] No text wraps unexpectedly at 360px screen width (minimum Android supported width)
- [ ] Finish panel covers 40% or less of the screen height in portrait orientation
- [ ] All tappable buttons are at least 88px tall (no exceptions, including close buttons)
- [ ] Timer font renders at 48px or larger; not downscaled below this on any supported device
- [ ] HUD does not obstruct the player athlete's position during any phase of the race
- [ ] All overlay close buttons are within thumb reach (top-right or bottom-center, within 60px of edge)
- [ ] No UI element is clipped by the notch or Dynamic Island safe zone on any tested device
- [ ] Scroll views have visible scroll indicators when content exceeds the viewport

---

## Mobile Readability Checklist

- [ ] Campus zones are readable (selectable, legible labels) from the main camera on a 375×667 screen
- [ ] Meet tier color (Tier1–Tier4 color coding) is visible on the HUD top banner without squinting
- [ ] Rhythm bar is visible and its hit window is readable without squinting on a 375px width screen
- [ ] Finish time renders as a hero number: large, high-contrast, the dominant element on the finish panel
- [ ] Player athlete silhouette is visually distinct from AI opponents in a pack of 8 runners at the race camera angle
- [ ] Sprint split times displayed in the HUD are readable at race pace (no sub-16px text)
- [ ] Wind reading "+X.X" notation is legible at the corner of the HUD panel during a race

---

## Performance Checklist

- [ ] Max draw calls: 120 in balanced preset (verified via Unity Frame Debugger at the finish line moment)
- [ ] Max draw calls: 200 in high preset (same verification method)
- [ ] Target frame rate: 30 FPS sustained over a full 400m race on a low-mid tier Android device
- [ ] Optional high preset: 60 FPS sustained over a full 100m race on current-gen iPhone
- [ ] GC allocations per frame: 0 during the active race loop (verified via Unity Profiler GC track — zero GC.Alloc on the GC row for the 30-second window of a 100m race)
- [ ] Campus hub scene load time: < 2.5 seconds cold load on a mid-tier Android device
- [ ] Stadium scene load time: < 1.8 seconds cold load on the same device
- [ ] Total texture memory: < 180 MB on balanced preset (verified via Memory Profiler snapshot)
- [ ] Total texture memory: < 320 MB on high preset
- [ ] Active particle system count: ≤ 12 simultaneously in worst-case scenario (night race + rain + confetti)
- [ ] Shadow distance: 35m on low preset, 60m on balanced preset, 100m on high preset
- [ ] Adaptive quality system active: shadow distance and crowd density reduce automatically when frame budget is exceeded for 3 consecutive seconds
- [ ] Crowd density fallback tested at 0.25 / 0.5 / 0.75 / 1.0 — no null refs or missing crowd geometry at any setting
- [ ] Shader variant count: no unexpected increase since last build (review build log for variant count delta)
- [ ] Object pools active: no `Instantiate` calls during race loop (verified by adding a breakpoint or log to Instantiate in test builds)

---

## Save Migration Checklist

- [ ] Version 1 → version 5 migration tested: a v1 save file loads without exceptions under the current migration chain
- [ ] Version 2 → version 5 migration tested
- [ ] Version 3 → version 5 migration tested
- [ ] Version 4 → version 5 migration tested
- [ ] All new fields introduced in versions 2–5 receive valid non-null defaults on migration from earlier versions
- [ ] `raceHistoryV2` initializes as an empty list (not null) for saves migrated from versions that did not include this field
- [ ] `seasonCalendar` is auto-populated with a valid default schedule for fresh saves and for saves migrated from versions without it
- [ ] `bibNumber` is assigned a value greater than 0 for all legacy saves that did not originally include it
- [ ] Save file written by this build is forward-compatible: a future migration pass can read it without corruption
- [ ] Save corruption recovery: if the save file is malformed JSON, the game launches with a fresh save and displays a recovery notice rather than crashing

---

## Build Automation Notes

All three commands below must be run before cutting a release build. Run them in order. Review each log file for errors before proceeding to the next command.

### Step 1 — URP Pipeline Verify
```
unity -batchmode -projectPath ./unity -executeMethod SetupUrpPipeline.Execute -quit -logFile unity-verify.log
```
Check `unity-verify.log` for: `SetupUrpPipeline completed successfully`. Any error in this log blocks the release build.

### Step 2 — Catalog Generation
```
unity -batchmode -projectPath ./unity -executeMethod SetupGameDataCatalog.Execute -quit -logFile unity-gamedata.log
```
Check `unity-gamedata.log` for: `Catalog generated: X disciplines, Y meets, Z opponents` with expected counts. Missing asset warnings in this log must be resolved before proceeding.

### Step 3 — Visual Materials
```
unity -batchmode -projectPath ./unity -executeMethod SetupVisualMaterials.Execute -quit -logFile unity-visual-materials.log
```
Check `unity-visual-materials.log` for: `Visual materials applied: X materials updated`. Any `MISSING_MATERIAL` or `HARDCODED_COLOR` warning must be resolved.

### Release Build Gate
- [ ] All three log files reviewed and clean
- [ ] No errors in any of the three logs
- [ ] No warnings of type `MISSING_MATERIAL`, `HARDCODED_COLOR`, `MISSING_ASSET`, or `NULL_REF` in any log

---

## Profiling Pass Notes

### Memory
- Use Unity Profiler → Memory module
- Take a snapshot immediately before race scene loads
- Take a second snapshot after the race scene is fully loaded and the first frame of the race has rendered
- Document the delta: total allocated memory increase must be < 150 MB on balanced preset
- Check for unexpected retained objects from the previous scene (hub NPCs, audio sources) — they should not appear in the post-load snapshot

### GC
- Open Unity Profiler → CPU Usage → GC.Alloc track
- Start profiling from the race countdown ("On your marks")
- Record through a complete 100m race to the finish line
- The GC.Alloc row must show zero allocations during the active race window
- Identify any allocation spikes and resolve them with object pooling or struct-based data

### Draw Calls
- Capture a frame with RenderDoc or Unity Frame Debugger at the finish line moment (highest on-screen complexity: athlete, crowd, weather, HUD all active simultaneously)
- Count draw calls in the Frame Debugger panel
- Balanced preset target: ≤ 120 draw calls
- High preset target: ≤ 200 draw calls
- Document the top 10 draw call contributors for future optimization reference

### Shader Variants
- Build the project for iOS and Android
- Check Project Settings → Graphics → Shader Stripping after the build completes
- Review the build log for `Shader variants included in build: X` — compare against baseline
- Any variant count increase of > 20% from the previous build requires investigation before release

### Crowd Density
- Set `crowdDensity = 1.0` and `stadiumTier = Tier4World` to find worst-case crowd rendering
- Run a 100m race and capture the frame at the finish line
- Record draw calls and frame time at this setting — this is the upper bound for the high preset
- Confirm that `crowdDensity = 0.25` reduces draw calls by at least 30% and maintains 30 FPS on a low-end device

---

## Roadmap Compliance Tracking

Rate each category 0 (not started) / 1 (in progress) / 2 (complete) for each of the 100 items in that category. Maximum score per category is 200 (100 items × 2).

Update this table at the end of each stage gate review.

| Category | Score | Notes |
|---|---|---|
| Visual Direction | ___/200 | |
| Campus World Building | ___/200 | |
| Stadium Architecture | ___/200 | |
| Materials / Lighting / Weather / VFX | ___/200 | |
| Athlete Modeling | ___/200 | |
| Animation / Motion | ___/200 | |
| Race Presentation / HUD | ___/200 | |
| Game Modes / AI / Systems | ___/200 | |
| Career / Hub / Progression | ___/200 | |
| Production Quality | ___/200 | |
| **Total** | **___/2000** | |

### Minimum Scores to Proceed

| Stage Gate | Minimum Total | Blocking Categories |
|---|---|---|
| Stage 1 complete | 400/2000 | Visual Direction ≥ 120, Materials ≥ 100 |
| Stage 2 complete | 700/2000 | Race Presentation ≥ 140, Game Modes ≥ 120 |
| Stage 3 complete | 1000/2000 | Career/Hub ≥ 160 |
| Stage 4 complete | 1200/2000 | No single category below 80 |
| Stage 5 complete | 1400/2000 | Production Quality ≥ 160 |
| Stage 6 complete | 1700/2000 | Athlete Modeling ≥ 180, Animation ≥ 180 |
| Stage 7 complete | 1900/2000 | All categories ≥ 160 |
| Release ready | 2000/2000 | All categories = 200 |

---

*Checklist last updated: 2026-05-20. Items 901–1000 of the RunCyra upgrade plan.*
