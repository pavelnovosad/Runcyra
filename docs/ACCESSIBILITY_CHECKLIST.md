# RunCyra Athletics – Accessibility & Inclusive UX Implementation Checklist
## 36-Screen Audit, Touch Target Remediation, Screen Reader Semantics & Dynamic Type Matrix

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** [`../design-system/runcyra-athletics/ACCESSIBILITY_KIT.md`](../design-system/runcyra-athletics/ACCESSIBILITY_KIT.md), [`DESIGN_IMPLEMENTATION_AUDIT.md`](DESIGN_IMPLEMENTATION_AUDIT.md)  
> **Target Scope:** All 36 Core Application Screens (`lib/screens/`)  
> **Target Audience:** Flutter Frontend Engineering, QA Testing, Accessibility Auditors  
> **Status:** Binding Implementation Checklist  

---

## 1. Executive Implementation Overview

High-performance athletic applications must be operable in the rain, under direct sunlight, during high cardiovascular stress, and by athletes using assistive technologies.

This checklist maps **all 36 screens** across the 6 accessibility pillars established in `ACCESSIBILITY_KIT.md`:
1. **WCAG AA/AAA Contrast:** Obsidian Dark ($\ge 4.5:1$) & Olympic Daylight calibrated tokens.
2. **Touch Target Ergonomics:** $\ge 44\times 44\text{ dp}$ minimum (with $\ge 48\times 48\text{ dp}$ athletic targets) and $\ge 8\text{ dp}$ inter-target spacing.
3. **Screen Reader Semantics:** Grouped VoiceOver/TalkBack labels with tabular pronunciation in EN and CS.
4. **Reduced-Motion Compliance:** Zero spring bounces, parallax, or shimmer sweeps when enabled.
5. **Visible Focus & Hardware Traversal:** 2.5px dual-ring focus indicator and logical keyboard tab order.
6. **Dynamic Type Resilience:** Up to 200% font scaling without `RenderFlex` overflow or clipped metrics.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ ACCESSIBILITY REMEDIATION SUMMARY MATRIX                                    │
├──────────┬─────────────────────────────┬────────────────┬───────────────────┤
│ Priority │ Category                    │ Screen Count   │ Primary Risks     │
├──────────┼─────────────────────────────┼────────────────┼───────────────────┤
│ P0       │ Critical Core Journey       │ 7 Screens      │ Sweaty touches,   │
│          │                             │                │ live HUD speech   │
│ P1       │ Major Feature Hubs          │ 15 Screens     │ Small chip targets│
│          │                             │                │ charts, 3D models │
│ P2       │ Sub-Screens & Utilities     │ 14 Screens     │ Text overflow,    │
│          │                             │                │ modal focus trap  │
├──────────┼─────────────────────────────┼────────────────┼───────────────────┤
│ TOTAL    │ Complete Application Footprint│ 36 Screens   │ 100% Covered      │
└──────────┴─────────────────────────────┴────────────────┴───────────────────┘
```

---

## 2. Priority P0: Critical Core User Journey (7 Screens)

These screens carry primary daily user engagement. Accessibility regressions here directly block core athletic workflows.

---

### [ ] Screen 01: `TodayScreen`
- **File:** `lib/screens/today_screen.dart`
- **Touch Targets:**
  - [ ] Enforce $\ge 48\times 48\text{ dp}$ on calendar week selector day pills (expand 28dp visual pill via `HitTestBehavior.opaque`).
  - [ ] Quick workout start button height set to $52\text{ dp}$ with minimum 8dp vertical separation from streak card.
- **Contrast & Theming:**
  - [ ] In Light Mode, readiness ring track switches from dark obsidian to `#E2E8F0` and active fill to `#0284C7` ($4.7:1$).
- **Screen Reader Semantics:**
  - [ ] Group readiness ring: `Semantics(label: 'Today Readiness Score', value: '88 out of 100, Optimal state', hint: 'Double tap to open recovery analysis')`.
  - [ ] CS Translation: `'Dnešní připravenost, 88 ze 100, optimální stav. Poklepejte pro analýzu regenerace.'`
- **Reduced-Motion:**
  - [ ] Disable circadian rhythm sine wave pulsation and readiness count-up ticker under `AppMotion.reduced(context)`.
- **Dynamic Type:**
  - [ ] Hero readiness score digits in `Barlow Condensed` capped at 1.4x scale; subtitle text wraps cleanly without card overflow.

---

### [ ] Screen 02: `WelcomeOnboardingScreen`
- **File:** `lib/screens/setup/welcome_onboarding_screen.dart`
- **Touch Targets:**
  - [ ] Primary "Get Started" CTA button height set to $52\text{ dp}$ (full width).
  - [ ] Carousel step indicator dots expanded from 8dp visual diameter to $44\times 44\text{ dp}$ touch hit-box.
- **Contrast & Theming:**
  - [ ] Step description body text verified $\ge 7.1:1$ against obsidian and porcelain backdrops.
- **Screen Reader Semantics:**
  - [ ] Step status announcement: `Semantics(label: 'Step {n} of 4: {step_title}', hint: 'Swipe left to advance')`.
  - [ ] Exclude decorative SVG stadium illustrations from screen reader tree (`ExcludeSemantics`).
- **Reduced-Motion:**
  - [ ] Carousel slide transition switches from horizontal slide to cross-fade (100ms) with zero parallax.
- **Dynamic Type:**
  - [ ] Onboarding headlines wrapped in `Flexible` inside `SingleChildScrollView` to prevent keyboard / large text clipping.

---

### [ ] Screen 03: `ActivityRecordingScreen`
- **File:** `lib/screens/training/activity_recording_screen.dart`
- **Touch Targets:**
  - [ ] Critical athletic controls: `Pause` ($64\times 64\text{ dp}$), `Stop` ($64\times 64\text{ dp}$), `Lap Split` ($56\times 56\text{ dp}$).
  - [ ] Physical inter-button spacing $\ge 16\text{ dp}$ (`space.md`) to prevent accidental session termination with sweaty hands.
- **Contrast & Theming:**
  - [ ] Outdoor High-Glare Mode: In light mode, timer and pace digits render in jet black `#000000` on white (`21:1` AAA contrast).
- **Screen Reader Semantics:**
  - [ ] Live region telemetry: announce split times every 1 km: `"Kilometer 3 split: 3 minutes 54 seconds"`.
  - [ ] CS Translation: `"Mezičas na třetím kilometru: 3 minuty a 54 sekund"`.
- **Reduced-Motion:**
  - [ ] Disable pulsating GPS beam animation and blinking heart icon under reduced motion.
- **Dynamic Type:**
  - [ ] Large metric HUD (Pace, Time, HR, Distance) organized in a 2x2 grid that wraps gracefully on small screens.

---

### [ ] Screen 04: `TrainingShell`
- **File:** `lib/screens/training/training_shell.dart`
- **Touch Targets:**
  - [ ] Sub-navigation tab items enforce minimum $48\text{ dp}$ height and $48\text{ dp}$ width.
- **Contrast & Theming:**
  - [ ] Active tab underline uses `#39E9FF` in dark mode ($14.2:1$) and `#0284C7` in light mode ($4.7:1$).
- **Screen Reader Semantics:**
  - [ ] Tab announce: `Semantics(selected: true, label: '{tabName} tab, 1 of 4', hint: 'Double tap to switch view')`.
- **Reduced-Motion:**
  - [ ] Tab swipe animation switches from sliding page view to instant index swap.
- **Dynamic Type:**
  - [ ] Tab text labels scale with `TextScaler`; auto-scrollable tab bar enabled when labels exceed screen width.

---

### [ ] Screen 05: `NutritionScreen`
- **File:** `lib/screens/nutrition/nutrition_screen.dart`
- **Touch Targets:**
  - [ ] "Log Fuel" FAB / action button satisfies $52\times 52\text{ dp}$.
  - [ ] Macro breakdown cards (Carbs, Protein, Fat) provide $\ge 48\text{ dp}$ touch areas.
- **Contrast & Theming:**
  - [ ] In Light Mode, Carbs (`#059669`), Protein (`#0284C7`), Fat (`#D97706`) all meet $\ge 4.5:1$ contrast against white card surface.
- **Screen Reader Semantics:**
  - [ ] Macro ring announce: `"Macronutrient budget: 140 grams protein consumed of 180 grams target, 78 percent completed"`.
  - [ ] CS Translation: `"Příjem živin: 140 gramů bílkovin ze 180 gramů, splněno na 78 procent"`.
- **Reduced-Motion:**
  - [ ] Progress ring fills immediately to target angle without elastic tween.
- **Dynamic Type:**
  - [ ] Food entry rows adapt from horizontal row to wrapped column when font scale exceeds 1.4x.

---

### [ ] Screen 06: `SettingsScreen`
- **File:** `lib/screens/profile/settings_screen.dart`
- **Touch Targets:**
  - [ ] All 9 settings category rows and switch tiles satisfy minimum $48\text{ dp}$ height.
  - [ ] `CyraSegmentedControl` segments (Theme, Language) enforce $\ge 44\text{ dp}$ height and $\ge 48\text{ dp}$ touch bounds.
- **Contrast & Theming:**
  - [ ] Switch thumb and track contrast in inactive state meets $\ge 3:1$ against surface background.
- **Screen Reader Semantics:**
  - [ ] Language toggle: `Semantics(button: true, label: 'App Language: English', hint: 'Double tap to select Czech')`.
  - [ ] CS Translation: `'Jazyk aplikace: Čeština. Poklepejte pro výběr angličtiny.'`
- **Reduced-Motion:**
  - [ ] Theme change transitions instantaneously without 300ms color tween.
- **Dynamic Type:**
  - [ ] Settings row titles wrap to 2 lines without clipping chevron icons.

---

### [ ] Screen 07: `ProfileScreen`
- **File:** `lib/screens/profile_screen.dart`
- **Touch Targets:**
  - [ ] Action buttons (Edit Profile, Share Athlete Card) satisfy $48\text{ dp}$ touch height.
  - [ ] Discipline PR badge chips satisfy $\ge 44\times 44\text{ dp}$ touch area.
- **Contrast & Theming:**
  - [ ] Gold trophy laurel badges verified $\ge 9.6:1$ (dark) and $\ge 4.5:1$ (light).
- **Screen Reader Semantics:**
  - [ ] Athlete identity: `Semantics(label: 'Athlete profile: Alexander Vance, Tier: Olympic Elite, Total Distance: 1,420 kilometers')`.
- **Reduced-Motion:**
  - [ ] Level progression ring displays final percentage without radial spin.
- **Dynamic Type:**
  - [ ] PR metric grid items adapt from 3 columns to 2 columns under large dynamic type.

---

## 3. Priority P1: Major Hubs & Core Workflows (15 Screens)

---

### [ ] Screen 08: `HomeScreen`
- **File:** `lib/screens/home_screen.dart`
- [ ] Metric cards provide $\ge 48\text{ dp}$ hit bounds; Semantics groups value and unit into one node.

### [ ] Screen 09: `CommandDeckScreen`
- **File:** `lib/screens/command_deck_screen.dart`
- [ ] Command tiles provide visible 2.5px focus rings for keyboard navigation; hardware arrow keys navigate grid.

### [ ] Screen 10: `TrainingPlanScreen`
- **File:** `lib/screens/training/training_plan_screen.dart`
- [ ] Microcycle phase indicators provide clear VoiceOver announcement: `"Week 3, Peak Speed Phase"`.

### [ ] Screen 11: `TrainingCalendarScreen`
- **File:** `lib/screens/training/training_calendar_screen.dart`
- [ ] Calendar day cells expanded to $44\times 44\text{ dp}$; VoiceOver announces date, day, and number of scheduled sessions.

### [ ] Screen 12: `TrainingSessionDetailScreen`
- **File:** `lib/screens/training/training_session_detail_screen.dart`
- [ ] Pace and elevation charts provide accessibility text summary table for blind athletes.

### [ ] Screen 13: `AddEditTrainingSessionScreen`
- **File:** `lib/screens/training/add_edit_training_session_screen.dart`
- [ ] Form input fields provide distinct labels and error states; date/time pickers operable via hardware keyboard.

### [ ] Screen 14: `NutritionCommandCenterScreen`
- **File:** `lib/screens/nutrition/nutrition_command_center_screen.dart`
- [ ] Metabolic rate charts announce target zones and caloric delta in plain language.

### [ ] Screen 15: `ScientificLabsScreen`
- **File:** `lib/screens/wellness/scientific_labs_screen.dart`
- [ ] Biomarker meters (lactic acid, creatine kinase) state clinical range status: `"Normal"`, `"Elevated"`, `"Critical"`.

### [ ] Screen 16: `BiochemicalLabScreen`
- **File:** `lib/screens/wellness/biochemical_lab_screen.dart`
- [ ] Blood test table rows meet WCAG AA contrast; reference ranges use text labels in addition to color pins.

### [ ] Screen 17: `RankingsScreen`
- **File:** `lib/screens/rankings_screen.dart`
- [ ] Discipline selector chips provide $\ge 44\times 44\text{ dp}$ touch areas and announced filter state.

### [ ] Screen 18: `AthleticsLeaderboardScreen`
- **File:** `lib/screens/athletics_leaderboard_screen.dart`
- [ ] Leaderboard row announces rank, athlete name, country, and split time in sequence.

### [ ] Screen 19: `MapScreen`
- **File:** `lib/screens/map/map_screen.dart`
- [ ] GPS map controls (Zoom In, Zoom Out, Center Location, Recenter) maintain $48\times 48\text{ dp}$ touch targets with tooltips.

### [ ] Screen 20: `CareerHubScreen`
- **File:** `lib/screens/game_mode/career_hub_screen.dart`
- [ ] Prestige level and tournament entry cards announce status and requirements for screen readers.

### [ ] Screen 21: `EquipmentShopScreen`
- **File:** `lib/screens/game_mode/equipment_shop_screen.dart`
- [ ] Spikes inventory tiles announce item name, tier, and purchase price in Olympic credits.

### [ ] Screen 22: `CharacterCreationScreen`
- **File:** `lib/screens/setup/character_creation_screen.dart`
- [ ] Customization sliders and attribute steppers support hardware arrow keys and VoiceOver value adjustments.

---

## 4. Priority P2: Utility & Specialized Screens (14 Screens)

---

### [ ] Screen 23: `EventHubScreen`
- **File:** `lib/screens/event_hub_screen.dart`
- [ ] Meet registration cards state meet date, venue, and deadline clearly; touch target $\ge 48\text{ dp}$.

### [ ] Screen 24: `MeetRadarScreen`
- **File:** `lib/screens/meet_radar_screen.dart`
- [ ] Radar pins provide text equivalent listing all meets within search radius.

### [ ] Screen 25: `ZoneCalibrationScreen`
- **File:** `lib/screens/training/zone_calibration_screen.dart`
- [ ] Heart rate zone steppers announce BPM boundaries; colors Z1–Z5 paired with clear numeric labels.

### [ ] Screen 26: `BarcodeScannerScreen`
- **File:** `lib/screens/nutrition/barcode_scanner_screen.dart`
- [ ] Camera viewfinder provides auditory beep and haptic feedback on successful scan; manual code entry fallback provided.

### [ ] Screen 27: `CustomFoodScreen`
- **File:** `lib/screens/nutrition/custom_food_screen.dart`
- [ ] Macronutrient entry fields use proper input types (`TextInputType.numberWithOptions(decimal: true)`).

### [ ] Screen 28: `RecipeHubScreen`
- **File:** `lib/screens/nutrition/recipe_hub_screen.dart`
- [ ] Recipe card tiles announce cooking time, protein content, and meal category.

### [ ] Screen 29: `GlucoseCommandCenterScreen`
- **File:** `lib/screens/nutrition/glucose_command_center_screen.dart`
- [ ] CGM glucose chart announces current level (`112 mg/dL`) and rate of change (`Stable`, `Rising`).

### [ ] Screen 30: `AthleticsWatchlistScreen`
- **File:** `lib/screens/athletics_watchlist_screen.dart`
- [ ] Unstar action button provides explicit confirmation and $\ge 48\times 48\text{ dp}$ hit area.

### [ ] Screen 31: `FantasyAthleticsScreen`
- **File:** `lib/screens/fantasy_athletics_screen.dart`
- [ ] Athlete pick tiles announce fantasy price and season points; budget status announced upon selection.

### [ ] Screen 32: `FeedScreen`
- **File:** `lib/screens/social/feed_screen.dart`
- [ ] Social feed post actions (Like, Comment, Share) provide $48\times 48\text{ dp}$ touch areas and active states.

### [ ] Screen 33: `ShoewiseRoutePlannerScreen`
- **File:** `lib/screens/map/shoewise_route_planner_screen.dart`
- [ ] Elevation route diagram provides accessible text description of total ascent, descent, and surface type.

### [ ] Screen 34: `MeetLobbyScreen`
- **File:** `lib/screens/game_mode/meet_lobby_screen.dart`
- [ ] Heat start button announces countdown status and lane assignment.

### [ ] Screen 35: `DailyChallengesScreen`
- **File:** `lib/screens/game_mode/daily_challenges_screen.dart`
- [ ] Challenge cards state progress bar percentage (`"3 of 5 sprints completed, 60 percent"`) and XP reward.

### [ ] Screen 36: `AchievementsScreen`
- **File:** `lib/screens/game_mode/achievements_screen.dart`
- [ ] Trophy cards announce medal tier (Gold, Silver, Bronze), unlock criteria, and unlocked date.

---

## 5. Engineering Acceptance Protocol

Every screen implementation PR must be certified by marking all 6 verification checks:

1. [ ] **Touch Target Inspection:** All buttons, icons, and selectable items satisfy $\ge 44 \times 44\text{ dp}$ bounds.
2. [ ] **Dual-Theme Contrast Check:** Verified $\ge 4.5:1$ across Obsidian Dark and Olympic Daylight.
3. [ ] **Screen Reader Walkthrough:** Screen navigable via VoiceOver/TalkBack with clear, natural pronunciation.
4. [ ] **Reduced-Motion Test:** OS "Reduce Motion" setting active eliminates springs, parallax, and shimmers.
5. [ ] **Keyboard / Switch Traversal:** Tab order follows visual hierarchy; focus ring is clearly visible.
6. [ ] **200% Font Scale Test:** Screen tested under 2.0x font scaling without layout overflow or clipped text.
