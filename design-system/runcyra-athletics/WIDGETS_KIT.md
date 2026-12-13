# RunCyra Athletics – Widgets & Live Activities Kit
## iOS Live Activities, Dynamic Island, Android Home Screen Widgets, Watch Complications & Wear OS Tiles

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `MASTER.md`, `tokens.json`, `MOTION_KIT.md`, `DARK_MODE_KIT.md`, `NOTIFICATION_KIT.md`, `ACCESSIBILITY_KIT.md`  
> **Target Framework:** Flutter + Native Host Bridges (iOS ActivityKit, WidgetKit, Android Glance / RemoteViews, Wear OS Tiles)  
> **Target Scope:** Lock Screen Live Activities, Dynamic Island, Android 4x2/2x2 Widgets, Apple Watch / Wear OS Complications  
> **Language Standard:** English-First (Mandatory canonical default) with complete Czech translations for `app_cs.arb`  

---

## 1. Executive Summary & Glancable Athletic Philosophy

Elite athletics takes place outside the bounds of a smartphone display. While sprinting on the track, pacing a 10,000m curve, or resting between intervals, an athlete cannot unlock their device, navigate menus, or interact with dense UI trees.

The **Cyber-Athletics Luxury Widgets & Live Activities System** extends RunCyra telemetry directly onto ambient system surfaces:
- **Lock Screen & StandBy Mode:** High-contrast, glanceable telemetry that remains readable through sweat, rain, and direct sunlight.
- **Dynamic Island:** Persistent ambient presence that expands into a tactile track HUD with zero application interruption.
- **Android Home Screen:** Modular 4x2 and 2x2 dashboard widgets bringing circadian readiness and one-tap workout ignition to the home launcher.
- **Smartwatch Dials (Apple Watch & Wear OS):** Micro-complications and wrist tiles delivering instant biometric readiness and heart rate zone feedback.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ RUN CYRA AMBIENT MULTI-DEVICE ARCHITECTURE                                  │
├──────────────────────────┬──────────────────────────┬───────────────────────┤
│ 1. iOS LIVE ACTIVITIES   │ 2. ANDROID WIDGETS       │ 3. WATCH COMPLICATIONS│
├──────────────────────────┼──────────────────────────┼───────────────────────┤
│ ActivityKit Lock Screen  │ Glance / RemoteViews     │ Apple Watch WidgetKit │
│ Dynamic Island (4 states)│ 4x2 Readiness & Plan     │ Wear OS Ambient Tiles │
│ Native Timer (Zero CPU)  │ 2x2 Quick Start Launcher │ Circular, Corner, Wide│
│ Tactile Lap/Pause CTAs   │ Light/Dark Responsive    │ 1-Tap Wrist Launch    │
└──────────────────────────┴──────────────────────────┴───────────────────────┘
```

---

## 2. iOS Live Activities & Dynamic Island (ActivityKit Architecture)

Live Activities provide continuous, real-time tracking during an active workout session initiated in `ActivityRecordingScreen`.

### 2.1 Lock Screen Banner Presentation (Expanded HUD)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ [100m Sprint] RUN CYRA TELEMETRY                       [● GPS 3D FIX] 12:44 │
│ ─────────────────────────────────────────────────────────────────────────── │
│   ELAPSED TIME          HEART RATE             PACE             DISTANCE    │
│   00:14.32              174 BPM (Z4)           03'42" /km       3.42 KM     │
│   (Barlow Tabular)      (Crimson Glow)         (Cyan Glow)      (White)     │
│ ─────────────────────────────────────────────────────────────────────────── │
│   [ ❚❚ PAUSE WORKOUT ]               [ ⚑ RECORD LAP SPLIT ]                 │
└─────────────────────────────────────────────────────────────────────────────┘
```

- **Visual Architecture:**
  - Background: Obsidian glass surface (`#070B19` at 85% opacity), 1px specular highlight rim `rgba(255, 255, 255, 0.08)`, 18px Gaussian blur.
  - Geometry: Full-width lockscreen banner with 16dp horizontal inset, 24dp corner radius.
  - Header: 24dp discipline icon (`sprint_100m.svg` in Laser Cyan `#39E9FF`), session title in Outfit Bold, and GPS fix pill (`#34D399`).
  - Primary Metric Cluster: 4-column athletic HUD rendered in **Barlow Condensed ExtraBold** with tabular figures to prevent horizontal digit jitter.
  - Interactive Action Row: Two iOS 17+ App Intent buttons (`Pause/Resume` and `Record Lap Split`), each satisfying $\ge 48\times 48\text{ dp}$ touch bounds with tactile haptic feedback.
- **StandBy Mode & Tinted Appearance:**
  - In iOS StandBy night mode, the banner automatically shifts to high-contrast monochrome crimson (`#FF3E55`) on deep obsidian black (`#000000`).

### 2.2 Dynamic Island Presentation States

The Dynamic Island morphs seamlessly across four hardware configurations:

```
A. COMPACT PRESENTATION:
   ┌──────────────────────────────────────────────┐
   │ ( ⚡ )                               00:14.3 │
   └──────────────────────────────────────────────┘
   Leading: Cyan Pacer Chevron    Trailing: Tabular Timer

B. MINIMAL PRESENTATION (Multi-App Shared):
   ┌───────┐
   │ ( ⚡ ) │  <- Cyan Pacer Glyph with live HR pulse
   └───────┘

C. EXPANDED PRESENTATION (Long-Press Inspection):
   ┌──────────────────────────────────────────────┐
   │ ( ⚡ ) 100m SPRINT             [GPS LOCK] ✕ │
   │                                              │
   │   TIME: 00:14.32         HEART RATE: 174 BPM │
   │   PACE: 03'42"           DISTANCE: 3.42 KM   │
   │                                              │
   │   [ ❚❚ PAUSE ]            [ ⚑ LAP SPLIT ]    │
   └──────────────────────────────────────────────┘
```

- **Compact Leading:** $24 \times 24\text{ dp}$ circular pod displaying the animated cyan pacer chevron (`#39E9FF`).
- **Compact Trailing:** Real-time split timer rendered with `Text(timerInterval: ...)` in `Barlow Condensed Bold` (`#F8FAFC`).
- **Minimal Presentation:** When another app shares the Dynamic Island, RunCyra contracts to an isolated detached circular bubble displaying a pulsing heart rate dot with color corresponding to the active zone (Z1–Z5).
- **Expanded Presentation:** Long-press opens a floating drop-down HUD presenting the 4-metric telemetry quadrant and dual interactive buttons (`Pause` and `Lap Split`).

### 2.3 Thermal Budget & Update Frequency
- **Zero-Battery CPU Rule:** Elapsed time is rendered exclusively using Apple's native `Text(timerInterval: ..., countsDown: false)`. The app process does **NOT** wake the CPU every millisecond.
- **State Push Throttling:** Background ActivityKit updates are throttled to a maximum of **1 update per 5 seconds** (or triggered immediately upon discrete events: lap split recorded, heart rate zone transition, or auto-pause).

---

## 3. Android Home Screen Widgets (Glance / RemoteViews Architecture)

RunCyra provides three modular home screen widgets designed for Android 12+ (Material You compatible while maintaining Cyber-Athletics Luxury geometry).

### 3.1 Widget 1: Today Readiness & Telemetry (4x2 Grid)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ 4x2 GRID                                                                    │
│ ┌──────────────────────┐  ┌──────────────────────────────────────────────┐  │
│ │  READINESS // 88%    │  │  NEXT SESSION                                │  │
│ │   ┌──────────────┐   │  │  6x200m Track Intervals                      │  │
│ │   │  88 OPTIMAL  │   │  │  Today @ 17:30 • Tartan Stadium A            │  │
│ │   └──────────────┘   │  │                                              │  │
│ │  HRV: 74ms • RESTED  │  │  [ ⚡ IGNITE WORKOUT ]                        │  │
│ └──────────────────────┘  └──────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

- **Grid Dimensions:** 4 columns $\times$ 2 rows (minimum size $260 \times 110\text{ dp}$).
- **Left Sector:** Circadian readiness circular gauge ($88\%$, Emerald Mint arc `#34D399`) with overnight HRV baseline.
- **Right Sector:** Next planned workout card with target time, discipline badge, and prominent "Ignite Workout" CTA button with deep link `runcyra://training/active?preset=6x200m`.
- **Responsive Resizing:**
  - Snaps from 4x2 down to 3x2: Hides HRV baseline text, preserves readiness gauge and Ignite button.
  - Expands to 4x3: Injects hydration progress bar and metabolic calorie budget ring.

### 3.2 Widget 2: Quick Workout Ignition (2x2 Grid)

```
┌──────────────────────────────┐
│ 2x2 GRID                     │
│   RUNCYRA ATHLETICS          │
│   ┌──────────────────────┐   │
│   │   [ ⚡ SPRINT ]       │   │
│   │   1-TAP QUICK START  │   │
│   └──────────────────────┘   │
│   STREAK: 14 DAYS ELITE      │
└──────────────────────────────┘
```

- **Grid Dimensions:** 2 columns $\times$ 2 rows (minimum size $130 \times 130\text{ dp}$).
- **Core Functionality:** Instant workout launcher triggering activity recording in 1 tap without opening navigation menus.
- **Dynamic Content:** Displays active training streak counter (Olympic Gold `#F59E0B`) and last practiced discipline icon.
- **Responsive Resizing:** Collapses to 2x1 horizontal pill (`[ ⚡ Start ] 14-Day Streak`).

### 3.3 Widget 3: Weekly Training Volume & Turf Conquest (4x2 Grid)

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ 4x2 GRID                                                                    │
│  WEEKLY VOLUME // 42.8 KM                        TARGET: 50.0 KM [85%]      │
│  █    █    █    █    █    █    ░                                            │
│  M    T    W    T    F    S    S      SECTORS HELD: 03 (ZÁTOPEK, PODIUM)    │
└─────────────────────────────────────────────────────────────────────────────┘
```

- **Visual Architecture:** 7-column athletic volume bar chart with cyan fill (`#39E9FF`) over obsidian track base, target completion percentage, and active territory conquest status.

### 3.4 Dual-Theme Widget Rendering

Widgets dynamically adapt to system appearance per `DARK_MODE_KIT.md`:
- **Dark Mode:** Surface `#070B19`, 1px specular rim `rgba(255,255,255,0.08)`, Laser Cyan accent `#39E9FF`, text `#F8FAFC`.
- **Light Mode:** Surface pure white `#FFFFFF`, 1px slate border `#E2E8F0`, Athletic Azure accent `#0284C7`, text `#0F172A`.
- **Material You Dynamic Color Option:** Athletes can toggle "Adapt to System Palette" in Settings; when enabled, secondary surfaces tint with OS wallpaper colors while keeping primary brand typography and tabular figures.

---

## 4. Smartwatch Complications & Wrist Tiles (Apple Watch & Wear OS)

Glanceable wrist complications provide instant feedback during workouts and daily recovery monitoring.

### 4.1 Complication Taxonomy

| Complication Family | Platform | Visual Architecture | Displayed Telemetry | Tap Action |
|---|---|---|---|---|
| **Circular** | Apple Watch (Graphic Circular) / Wear OS (Circular) | 0–100 radial gauge arc with color shift (Mint $>80$, Gold $50-79$, Crimson $<50$) | Daily Readiness Score (`88`) | `runcyra://today/readiness` |
| **Corner** | Apple Watch (Graphic Corner) | Curved top gauge track with bottom metric text | Current Heart Rate Zone (`Z4 // 174`) | `runcyra://training/active` |
| **Inline / Rectangular** | Apple Watch (Graphic Rectangular) / Wear OS (Box) | Two-line athletic header + split metric | `6x200m SPRINT @ 17:30` / `PB: 00:09.58` | `runcyra://training/plan` |
| **Wrist Tile** | Wear OS Tile / Apple Watch Smart Stack | Full-screen ambient card with 1-tap quick start and battery telemetry | Recovery Status + 1-Tap Start Button | Launches live session |

---

## 5. Complete Bilingual Copywriting Matrix (EN-First + CS)

All widget text adheres to the **English-First Mandate**: English is canonical default, Czech translations are defined for `app_cs.arb`.

### 5.1 iOS Live Activities & Lock Screen HUD

| Component Element | Canonical English Text | Czech Translation (`app_cs.arb`) |
|---|---|---|
| **Session Header** | `RUN CYRA TELEMETRY` | `RUNCYRA TELEMETRIE` |
| **Elapsed Time Label** | `ELAPSED TIME` | `ČAS TRÉNINKU` |
| **Heart Rate Label** | `HEART RATE` | `TEPOVÁ FREKVENCE` |
| **Pace Label** | `CURRENT PACE` | `AKTUÁLNÍ TEMPO` |
| **Distance Label** | `DISTANCE` | `VZDIÁLENOST` |
| **Pause Button CTA** | `Pause Workout` | `Pozastavit` |
| **Resume Button CTA** | `Resume Workout` | `Pokračovat` |
| **Lap Split Button CTA** | `Lap Split` | `Mezičas` |
| **GPS Fix Acquired** | `GPS 3D LOCK` | `GPS ZAMČENO` |
| **GPS Signal Lost** | `GPS DEGRADED` | `GPS SLABÝ` |

### 5.2 Android Home Screen Widgets

| Widget Identifier | Canonical English Copy | Czech Translation (`app_cs.arb`) |
|---|---|---|
| **Readiness Title (4x2)** | `Today's Readiness` | `Dnešní připravenost` |
| **Readiness Optimal Pill** | `Optimal State // 88%` | `Optimální stav // 88 %` |
| **Readiness Rest Pill** | `Rest & Recover // 42%` | `Klid a regenerace // 42 %` |
| **Next Session Header** | `UPCOMING SESSION` | `PLÁNOVANÝ TRÉNINK` |
| **Quick Start CTA (2x2)** | `Ignite Workout` | `Zahájit trénink` |
| **Weekly Volume Header** | `WEEKLY VOLUME` | `TÝDNÍ OBJEM` |
| **Streak Status Pill** | `{count}-Day Elite Streak` | `{count} dní elitní série` |
| **Turf Conquest Status** | `{count} Sectors Defended` | `{count} sektorů obhájeno` |

### 5.3 Smartwatch Complications

| Complication Family | Canonical English String | Czech Translation (`app_cs.arb`) |
|---|---|---|
| **Readiness Arc** | `READY: {score}%` | `PŘIPR: {score}%` |
| **HR Zone Label** | `ZONE {z} // {bpm} BPM` | `ZÓNA {z} // {bpm} BPM` |
| **Interval Countdown** | `NEXT: {discipline} @ {time}` | `DALŠÍ: {discipline} V {time}` |
| **Wrist Quick Launch** | `TAP TO SPRINT` | `KLEPNUTÍM SPUSTIT` |

---

## 6. Cross-System Architectural Integration

The Widgets Kit harmonizes with RunCyra's foundational design kits:

### 6.1 `NOTIFICATION_KIT.md` Pairing
- **Handoff Sequence:** When an athlete taps `Start Workout` on a `notif_workout_ignition` push notification, the application transitions directly into `ActivityRecordingScreen` and immediately spawns the iOS Live Activity and Dynamic Island state.
- **Deep Linking Protocol:** All widget action buttons invoke deterministic `runcyra://` URIs:
  - `runcyra://training/active?discipline=sprint_100m`
  - `runcyra://today/readiness`
  - `runcyra://training/action?type=lap`

### 6.2 `MOTION_KIT.md` Kinetic Rules
- **Tabular Figures Mandate:** All timer digits and split numbers rendered in widgets and Live Activities must enforce `FontFeature.tabularFigures()` within `Barlow Condensed` to prevent digits from wobbling horizontally during active counting.
- **Button Press Physics:** Interactive widget buttons on iOS and Android incorporate 120ms press-down scaling (`0.96`) and instant haptic feedback (`HapticFeedback.selectionClick()`).

### 6.3 `ACCESSIBILITY_KIT.md` Compliance
- **Touch Target Integrity:** Every interactive button on lockscreen banners and Android widgets strictly satisfies minimum $\ge 48 \times 48\text{ dp}$ hit bounds.
- **Screen Reader Announcements:** VoiceOver and TalkBack announce widget states as consolidated semantic sentences (e.g. *"Workout in progress: 14 minutes 32 seconds, distance 3.42 kilometers, heart rate 174 beats per minute"*).
- **Wallpaper Contrast Protection:** All widget containers utilize solid obsidian (`#070B19`) or porcelain (`#FFFFFF`) backings with 1px borders to guarantee WCAG AAA contrast regardless of user wallpaper imagery.

---

## 7. QA Acceptance & Multi-Device Testing Protocol

Every widget PR must pass this 8-point verification checklist before release:

- [ ] **ActivityKit Lifecycle:** Live Activity launches seamlessly when workout begins and terminates immediately when workout is saved.
- [ ] **Dynamic Island Transitions:** Smooth morphing between Compact Leading/Trailing, Minimal, and Expanded states without layout flicker.
- [ ] **Zero CPU Polling:** Verification that Live Activity timers utilize native `Text(timerInterval: ...)` without executing high-frequency Flutter background timers.
- [ ] **Android Resizing Robustness:** Widgets resize cleanly between 2x2, 3x2, 4x2, and 4x3 without text clipping or layout overflow errors.
- [ ] **Dual-Theme Contrast Check:** Verified $\ge 4.5:1$ contrast in both Dark and Light modes across all widget text and icons.
- [ ] **Deep Link Routing:** Tapping any widget CTA or complication routes directly to the correct screen without intermediate splash pauses.
- [ ] **StandBy Mode Integrity:** Lock Screen Live Activity adapts cleanly to iOS StandBy night mode (monochrome red on black).
- [ ] **Bilingual String Verification:** English labels load by default; Czech text loads without text truncation across all widget layouts.
