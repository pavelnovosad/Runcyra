# RunCyra Athletics – Notification & Engagement Kit
## System Push, In-App HUD Banners, Haptic Choreography, Quiet Hours & Deep Link Architecture

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `MASTER.md`, `tokens.json`, `MOTION_KIT.md`, `DARK_MODE_KIT.md`  
> **Target Framework:** Flutter (iOS / Android / macOS / Web)  
> **Target Scope:** System Push (APNs / FCM) & In-App Floating HUDs across all 36 screens  
> **Language Standard:** English-First (Mandatory canonical default) with complete Czech translations for `app_cs.arb`  

---

## 1. Executive Summary & Athletic Notification Philosophy

In Olympic performance software, notifications are not marketing annoyances—they are **telemetric coaching cues**. Poorly timed, spammy, or generic notifications disrupt athletic focus, break circadian sleep rhythms, and erode user trust.

The **Cyber-Athletics Luxury Notification System** operates on three core principles:

1. **High Signal, Zero Spam:** Every alert delivers actionable athletic telemetry (e.g. readiness scores, split breakdowns, contested turf, low sensor batteries). Generic marketing blasts are strictly forbidden.
2. **Circadian Sleep Protection (Quiet Hours):** Zero notifications during athlete recovery hours (`22:00 – 06:30` by default), preventing cortisol spikes and sleep disruption.
3. **Tactile & Kinetic Choreography:** Every alert pairs visual glassmorphic elevation with deterministic haptic impulses (`selectionClick`, `mediumImpact`, `heavyImpact`) and fluid easing curves defined in `MOTION_KIT.md`.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ NOTIFICATION DELIVERY ARCHITECTURE                                         │
├──────────────────────────────┬──────────────────────────────────────────────┤
│ 1. SYSTEM PUSH (APNs / FCM)  │ 2. IN-APP FLOATING HUD (CyraBanner)          │
├──────────────────────────────┼──────────────────────────────────────────────┤
│ Delivered when app is closed │ Rendered while athlete is inside the app     │
│ Deep-links to exact screen   │ Glassmorphic pill, 1px specular rim          │
│ Action buttons on lockscreen │ Inline tactile CTAs + swipe-up dismiss       │
│ Category-based priority      │ Suppressed during active workout recording   │
└──────────────────────────────┴──────────────────────────────────────────────┘
```

---

## 2. Notification Taxonomy & Functional Categories

Alerts are partitioned into four distinct functional tiers, each paired with a dedicated signature accent token and haptic profile:

### 2.1 Category Summary Matrix

| Category Tier | Signature Accent Token | Hex Value | Primary Purpose | Haptic Impulse Profile |
|---|---|---|---|---|
| **Tier A: Training & Readiness** | `--color-accent-training` | `#39E9FF` (Cyan) | Circadian readiness, workout ignition, fueling cues | `HapticFeedback.lightImpact()` |
| **Tier B: Records & Milestones** | `--color-accent-gold` | `#F59E0B` (Gold) | Personal Bests broken, streak milestones, trophy unlocked | `HapticFeedback.heavyImpact()` (Dual pulse) |
| **Tier C: Turf & Club Relays** | `--color-accent-social` / `game`| `#FF3E55` / `#3778FF` | Turf sector contested, club relay baton pass, duel challenge | `HapticFeedback.mediumImpact()` |
| **Tier D: System & Telemetry** | `--color-accent-nutrition` / `warn`| `#34D399` / `#FBBF24` | BLE sensor battery low, vault encrypted, offline queue | `HapticFeedback.selectionClick()` |

---

## 3. Bilingual Copywriting Matrix (EN-First + CS)

All notifications strictly follow the **English-First Mandate**: the English text is canonical and stored under structured keys. Czech translations are provided for `app_cs.arb`.

### 3.1 Tier A: Training & Physiological Readiness

| Notification ID | Canonical English Title | Canonical English Body | Action CTA (EN) | Czech Title (`app_cs.arb`) | Czech Body | Action CTA (CS) |
|---|---|---|---|---|---|---|
| `notif_readiness_morning` | **Morning Readiness // 88%** | Circadian HRV is optimal. Tartan lanes are prime for high-intensity intervals. | **View Telemetry** | **Ranní připravenost // 88 %** | Noční HRV je optimální. Váš organismus je připraven na intenzivní úseky. | **Zobrazit data** |
| `notif_workout_ignition` | **Track Ignition // 15 Min** | Target session starts soon: 6x200m curve sprints. Begin dynamic warm-up. | **Start Workout** | **Příprava na start // 15 min** | Blíží se plánovaný trénink: 6x200m zatáčkové sprinty. Začněte rozcvičku. | **Spustit trénink** |
| `notif_fueling_window` | **Pre-Workout Fueling** | Optimal 45-minute carbohydrate window open. Consume 30g rapid glycogen. | **Log Nutrition** | **Předtréninkové palivo** | Optimální 45min okno pro sacharidy. Doplňte 30 g rychlého glykogenu. | **Zapsat výživu** |
| `notif_recovery_rest` | **Rest Day Active** | High muscular fatigue detected. Prioritize cryotherapy, sleep, and hydration. | **Review Metrics** | **Režim regenerace aktivní** | Detekována vysoká svalová únava. Zaměřte se na spánek, hydrataci a klid. | **Přehled metrik** |

### 3.2 Tier B: Personal Bests & Olympic Records

| Notification ID | Canonical English Title | Canonical English Body | Action CTA (EN) | Czech Title (`app_cs.arb`) | Czech Body | Action CTA (CS) |
|---|---|---|---|---|---|---|
| `notif_pb_crushed` | **NEW PERSONAL BEST!** | 100m Sprint time: **00:09.58** (-0.14s). Olympic Gold tier unlocked! | **Share Result** | **NOVÝ OSOBNÍ REKORD!** | Čas na 100m: **00:09.58** (-0,14 s). Překonán limit olympijské elity! | **Sdílet výsledek** |
| `notif_streak_milestone` | **30-Day Training Streak** | 30 consecutive days of athletic discipline logged. Consistency is elite. | **View Trophy** | **Série 30 dní tréninku** | 30 po sobě jdoucích dnů sportovní disciplíny. Konzistence je základ úspěchu. | **Zobrazit trofej** |
| `notif_streak_warning` | **Streak Danger // 3 Hours** | Complete a session or log active recovery before midnight to defend your streak. | **Quick Session** | **Ohrožení série // 3 hodiny** | Zaznamenejte trénink nebo regeneraci do půlnoci pro udržení série. | **Rychlý trénink** |
| `notif_world_athletics_top`| **WA Top List Ranking** | Your 400m split placed you in the Top 5% of regional World Athletics rankings. | **View Standings** | **Žebříček World Athletics** | Váš mezičas na 400m vás posunul do nejlepších 5 % regionálního žebříčku. | **Zobrazit žebříček**|

### 3.3 Tier C: Territory Conquest, Relays & Club Community

| Notification ID | Canonical English Title | Canonical English Body | Action CTA (EN) | Czech Title (`app_cs.arb`) | Czech Body | Action CTA (CS) |
|---|---|---|---|---|---|---|
| `notif_turf_contested` | **Sector 07 Under Attack!** | A rival runner is currently challenging your lap time in Sector Zátopek. | **Defend Sector** | **Sektor 07 je napaden!** | Soupeř právě útočí na váš nejlepší čas v sektoru Zátopek. | **Bránit sektor** |
| `notif_turf_claimed` | **Territory Captured** | Sector 04 Olympic Oval claimed by your club. +500 Conquest XP awarded. | **View 3D Radar** | **Území dobyto** | Sektor 04 Olympijský ovál byl obsazen vaším klubem. Získáno +500 XP. | **Zobrazit 3D radar**|
| `notif_relay_baton_pass` | **Relay Baton Incoming** | Teammate Sarah passed you the virtual 4x400m baton. Your split leg begins now. | **Accept Baton** | **Předávka štafetového kolíku**| Týmová kolegyně Sarah vám předala kolík ve štafetě 4x400m. Váš úsek začíná. | **Převzít štafetu** |
| `notif_club_duel_invite` | **Head-to-Head Challenge** | Marcus challenged you to a 5000m curve duel. Will you step onto the track? | **Accept Duel** | **Výzva na přímý duel** | Marcus vás vyzval na souboj na 5000m. Přijmete výzvu na dráze? | **Přijmout duel** |

### 3.4 Tier D: Sovereign System, Hardware & Security

| Notification ID | Canonical English Title | Canonical English Body | Action CTA (EN) | Czech Title (`app_cs.arb`) | Czech Body | Action CTA (CS) |
|---|---|---|---|---|---|---|
| `notif_sensor_battery_low` | **Sensor Battery Low // 15%** | BLE Heart Rate Strap battery is critical. Recharge before your next sprint. | **Check Sensors** | **Slabá baterie senzoru // 15 %**| Baterie hrudního pásu je kriticky vybitá. Dobijte senzor před tréninkem. | **Správa senzorů** |
| `notif_vault_backup_done` | **Local Vault Encrypted** | Sovereign SQLite backup created successfully. 100% offline data protected. | **View Storage** | **Lokální trezor zašifrován** | Záloha databáze proběhla úspěšně. Data jsou chráněna offline. | **Správa úložiště**|
| `notif_offline_synced` | **Queued Telemetry Synced** | 4 offline workout sessions successfully uploaded to club cloud ledger. | **View Ledger** | **Offline záznamy odeslány** | 4 offline tréninky byly úspěšně synchronizovány s klubovým přehledem. | **Zobrazit přehled**|

---

## 4. In-App HUD Banner Anatomy & Kinetic Design

While the athlete is actively using RunCyra, alerts are rendered as a floating frosted glass pill—**`CyraNotificationBanner`**—at the top of the viewport.

### 4.1 Component Geometry & Styling

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ 16dp                                                                   16dp │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │ ┌────┐                                                      ┌───────┐ │  │
│  │ │ ⚡ │  NEW PERSONAL BEST!                           [12:44] │   ✕   │ │  │
│  │ └────┘  100m Sprint time: 00:09.58 (-0.14s PB)              └───────┘ │  │
│  │                                                                       │  │
│  │         [ SHARE RESULT ]            [ DISMISS ]                       │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

- **Margins & Bounds:** Horizontal margin `16 dp`, top margin equal to `MediaQuery.of(context).padding.top + 8 dp`. Max width `480 dp` (centered on tablets/desktop).
- **Glassmorphic Surface:**
  - Dark Mode: Surface `#070B19` with `rgba(255, 255, 255, 0.08)` 1px specular rim, backdrop blur `18.0 px`.
  - Light Mode: Pure white `#FFFFFF` with `rgba(15, 23, 42, 0.08)` 1px slate border, diffuse drop shadow `0 8px 24px rgba(15,23,42,0.12)`.
- **Leading Badge Container:** $40 \times 40\text{ dp}$ squircle with category-specific glowing accent rim and illuminated vector icon.
- **Action Buttons:** Standard `CyraButton.ghost` and `CyraButton.primary` (compact height `36 dp`, touch hit-box padded to $44\text{ dp}$).

### 4.2 Kinetic Choreography (`MOTION_KIT.md` Pairing)

- **Entrance:**
  - Starts at $Y = -120\text{ dp}$ above screen top.
  - Glides downward over **320 ms** using `AppCurves.emphasized` (`cubic-bezier(0.23, 1, 0.32, 1)`).
  - Scale animates from `0.94` $\rightarrow$ `1.0`.
  - Accompanied by category haptic impulse at $T = 0\text{ ms}$.
- **Exit & Auto-Dismissal:**
  - Auto-dismiss timer: **5.5 seconds** of inactivity.
  - User Dismissal: Athlete can swipe upwards; dismissal triggers if drag velocity $> 400\text{ dp/s}$ or displacement $> 40\text{ dp}$.
  - Exit transition: Glides upwards over **180 ms** using `AppCurves.standard` with opacity fade to `0.0`.
- **Reduced-Motion Mode:**
  - If `AppMotion.reduced(context)` is active, slide animations are replaced with a crisp **120 ms opacity cross-fade** without vertical translation.

### 4.3 Active Workout Suppression Rule (CRITICAL)
> [!IMPORTANT]
> **Active Workout Shield:**  
> When the athlete is actively recording a workout (`ActivityRecordingScreen`), all non-critical in-app banners (Social, Milestones, Tips) are **strictly suppressed** to prevent touch obstruction. Only critical hardware safety alerts (e.g. Heart Rate BLE Disconnect, GPS Fix Lost) are displayed as compact HUD warning pills.

---

## 5. Quiet Hours & Circadian Sleep Protection

Elite athletic adaptation occurs during deep recovery sleep. Notification sounds or vibrations between 22:00 and 06:30 induce micro-awakenings and impair autonomic nervous system balance (measured via HRV).

### 5.1 Architecture & Rules
- **Default Window:** `22:00` to `06:30` local athlete time.
- **User Customizable:** Athletes can adjust their quiet window in `SettingsScreen`.
- **Suppression Protocol:**
  - Push notifications during Quiet Hours are delivered **silently** (no audible chime, no haptic vibration, badge only).
  - Training morning readiness alerts are scheduled to trigger immediately at the conclusion of Quiet Hours (e.g. at `06:30:00`).
- **Emergency Exception:** Critical biometric safety warnings (e.g. resting heart rate abnormally elevated above safety threshold) can bypass Quiet Hours if explicitly authorized by the athlete.

---

## 6. Consent Management & Settings Integration

To maximize push notification opt-in rates while respecting user autonomy, RunCyra prohibits prompting the native system permission dialog upon initial app launch.

### 6.1 Soft Opt-In Pre-Permission Primer (`CyraNotificationPrimerSheet`)
Before requesting native iOS/Android permissions, display a branded bottom sheet explaining the athletic utility:
- **Visual:** Vector illustration `empty_stats_analytics.svg` with glowing cyan pulse.
- **Copy:** *"Enable Precision Telemetry: Receive instantaneous alerts for World Record splits, circadian readiness, and club turf defense."*
- **CTAs:** `[ Enable Notifications ]` (triggers native prompt) and `[ Maybe Later ]` (dismisses without burning system permission opportunity).

### 6.2 Settings Notification Channel Toggles (`lib/screens/profile/settings_screen.dart`)

The Settings screen provides fine-grained switches:

```dart
// Settings Notification Channels Structure
class NotificationPreferences {
  bool trainingAndReadiness = true;  // Morning HRV, workout reminders
  bool recordsAndMilestones = true;  // Personal Bests, streak milestones
  bool turfAndClubRelays = true;     // Sector attacks, baton passes
  bool sensorHardware = true;        // Low battery, BLE disconnect
  bool quietHoursEnabled = true;     // Silence alerts during sleep
  TimeOfDay quietHoursStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay quietHoursEnd = const TimeOfDay(hour: 6, minute: 30);
}
```

---

## 7. Universal Deep Link Schema (`runcyra://`)

Every push notification and in-app banner payload includes a deterministic `runcyra://` deep-link URI that routes directly to the relevant destination:

| Target Destination | Deep Link URI Schema | Fallback Route | Purpose |
|---|---|---|---|
| **Today Hub & Readiness** | `runcyra://today/readiness` | `TodayScreen` | Opens morning HRV readiness analysis sheet |
| **Workout Detail** | `runcyra://training/session/{session_id}` | `TrainingShell` | Opens post-workout telemetry charts and splits |
| **Start Live Workout** | `runcyra://training/active?discipline={key}` | `ActivityRecordingScreen`| Launches live GPS tracking with selected event |
| **Personal Best Milestone**| `runcyra://records/pb/{discipline_key}` | `ProfileScreen` | Displays gold medal badge and slit-scan card |
| **Turf Sector Conquest** | `runcyra://map/sector/{sector_id}` | `MapScreen` | Centers 3D radar map on contested sector |
| **Club Relay Baton** | `runcyra://social/relay/{relay_id}` | `SocialScreen` | Opens relay handoff acceptance dialog |
| **Head-to-Head Duel** | `runcyra://social/duel/{duel_id}` | `SocialScreen` | Opens competitor duel challenge modal |
| **Equipment & Sensors** | `runcyra://settings/sensors` | `SettingsScreen` | Opens BLE sensor scan and battery status |
| **Notification Settings** | `runcyra://settings/notifications` | `SettingsScreen` | Opens quiet hours and notification toggles |

---

## 8. Screen Integration & Presentation Priority Matrix

Mapping where notifications are displayed, managed, and suppressed across the 36 application screens:

### 8.1 Priority P0: Critical Core Funnel (7 Screens)

| # | Screen File | Notification Behavior & Presentation Policy |
|---|---|---|
| **01** | `lib/screens/today_screen.dart` | Primary presentation zone for In-App HUD banners. Morning readiness prompt anchors at screen top. |
| **02** | `lib/screens/setup/welcome_onboarding_screen.dart` | In-app banners strictly disabled during onboarding. Presents `CyraNotificationPrimerSheet` on Step 4. |
| **03** | `lib/screens/training/activity_recording_screen.dart` | **HUD SHIELD ACTIVE:** All non-critical banners suppressed. Only hardware/GPS disconnect pills allowed. |
| **04** | `lib/screens/training/training_shell.dart` | Presents pre-workout ignition banners and session countdowns. |
| **05** | `lib/screens/nutrition/nutrition_screen.dart` | Presents pre/post-workout fueling window reminders. |
| **06** | `lib/screens/profile/settings_screen.dart` | **Management Hub:** Houses all 5 notification channel switches and Quiet Hours time configurators. |
| **07** | `lib/screens/profile_screen.dart` | Presents Personal Best celebration popups and trophy unlocked banners. |

### 8.2 Priority P1: Major Feature Hubs (15 Screens)

| # | Screen File | Notification Presentation Policy |
|---|---|---|
| **08** | `lib/screens/home_screen.dart` | General banner presentation zone. Displays daily streak alerts and club notices. |
| **09** | `lib/screens/command_deck_screen.dart` | System command alerts and telemetry sync confirmations displayed as top pills. |
| **10** | `lib/screens/training/training_plan_screen.dart` | Microcycle phase transition notifications (e.g. "Entering Peak Speed Phase"). |
| **11** | `lib/screens/training/training_calendar_screen.dart` | Displays scheduled workout reminder banners for selected dates. |
| **12** | `lib/screens/training/training_session_detail_screen.dart` | Displays personal best comparison banners and share result prompts. |
| **13** | `lib/screens/training/add_edit_training_session_screen.dart` | Banners suppressed during manual form input. |
| **14** | `lib/screens/nutrition/nutrition_command_center_screen.dart` | Displays metabolic fueling alerts and hydration deficit notices. |
| **15** | `lib/screens/wellness/scientific_labs_screen.dart` | Displays lab panel sync confirmation and biomarker status notifications. |
| **16** | `lib/screens/wellness/biochemical_lab_screen.dart` | Displays critical recovery enzyme warnings (elevated creatine kinase). |
| **17** | `lib/screens/rankings_screen.dart` | Displays World Athletics top list advancement alerts. |
| **18** | `lib/screens/athletics_leaderboard_screen.dart` | Displays rank overtake alerts (e.g. "Athlete X posted faster heat time"). |
| **19** | `lib/screens/map/map_screen.dart` | Displays contested turf conquest banners with deep link to sector coordinates. |
| **20** | `lib/screens/game_mode/career_hub_screen.dart` | Displays tournament invitation alerts and Olympic Village sponsor bonuses. |
| **21** | `lib/screens/game_mode/equipment_shop_screen.dart` | Displays new spikes unlock alerts and sponsor discount notifications. |
| **22** | `lib/screens/setup/character_creation_screen.dart` | Banners suppressed during character creation. |

### 8.3 Priority P2: Utility & Supporting Views (14 Screens)

| # | Screen File | Notification Presentation Policy |
|---|---|---|
| **23** | `lib/screens/event_hub_screen.dart` | Displays track meet entry deadline reminders. |
| **24** | `lib/screens/meet_radar_screen.dart` | Displays newly indexed certified meets in athlete's geographic radius. |
| **25** | `lib/screens/training/zone_calibration_screen.dart` | Displays zone threshold recalculation alerts. |
| **26** | `lib/screens/nutrition/barcode_scanner_screen.dart` | Banners suppressed while camera viewfinder is active. |
| **27** | `lib/screens/nutrition/custom_food_screen.dart` | Banners suppressed during food macro entry. |
| **28** | `lib/screens/nutrition/recipe_hub_screen.dart` | Displays recipe recommendations matching post-workout glycogen deficit. |
| **29** | `lib/screens/nutrition/glucose_command_center_screen.dart` | Displays continuous glucose spike and drop alerts. |
| **30** | `lib/screens/athletics_watchlist_screen.dart` | Displays split alerts for starred competitor athletes. |
| **31** | `lib/screens/fantasy_athletics_screen.dart` | Displays fantasy roster deadline and points calculation notifications. |
| **32** | `lib/screens/social/feed_screen.dart` | Displays club teammate workout shares and kudos alerts. |
| **33** | `lib/screens/map/shoewise_route_planner_screen.dart` | Displays route generation completion notices. |
| **34** | `lib/screens/game_mode/meet_lobby_screen.dart` | Displays heat countdown and starting block call-room alerts. |
| **35** | `lib/screens/game_mode/daily_challenges_screen.dart` | Displays daily challenge reset and bounty completion notices. |
| **36** | `lib/screens/game_mode/achievements_screen.dart` | Displays medal tier unlocked celebratory banners. |

---

## 9. QA Acceptance Criteria

Every PR touching notifications must satisfy this 8-point verification checklist:

- [ ] **Soft Opt-In Primer:** System push permission dialog is NEVER prompted on app launch without the athlete first interacting with `CyraNotificationPrimerSheet`.
- [ ] **Quiet Hours Enforcement:** Notifications generated between 22:00 and 06:30 remain silent with no haptics or audio.
- [ ] **Workout HUD Shield:** Zero non-critical in-app banners appear during active workout recording (`ActivityRecordingScreen`).
- [ ] **Haptic Latency & Profile:** Haptic feedback matches category profile (`selectionClick`, `lightImpact`, `mediumImpact`, `heavyImpact`).
- [ ] **Auto-Dismissal & Swipe:** In-app HUD banners auto-dismiss after 5.5 seconds and dismiss smoothly on upward swipe.
- [ ] **Deep Link Integrity:** Tapping any push or in-app notification navigates cleanly to the specified `runcyra://` route.
- [ ] **Reduced-Motion Respect:** With reduced motion enabled, banner entrance/exit uses opacity fade without vertical slide.
- [ ] **Bilingual String Verification:** All notifications load in canonical English by default; Czech text loads without truncation when locale is `cs`.
