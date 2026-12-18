# RunCyra Athletics – Year-in-Review Kit (Apex Ledger)
## Annual Wrapped Retrospective, 7-Card Storytelling Flow, Social Share Templates & Cryptographic Verification

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** [`MASTER.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/MASTER.md), [`SOCIAL_SHARE_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/SOCIAL_SHARE_KIT.md), [`MOTION_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/MOTION_KIT.md), [`DARK_MODE_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/DARK_MODE_KIT.md)  
> **Target Framework:** Flutter (`lib/screens/`) + Native Social Host Bridges (Instagram Stories, TikTok, System Share Sheet)  
> **Format Standard:** 1080×1920 px (9:16 Portrait Stories) & In-App Segmented Story Viewer  
> **Deep Link Routing:** `runcyra://review/<year>` (e.g. `runcyra://review/2026`)  
> **Language Standard:** English-First (Mandatory canonical default) with complete Czech translations for `app_cs.arb`  

---

## 1. Executive Summary & Retrospective Philosophy

Generic consumer apps summarize a user's year with cartoon illustrations and trivial badges. In the world of Olympic track and cyber-athletics, an annual review is an **inviolable ledger of sweat, milliseconds shaved, physiological adaptation, and competitive grit**.

The **RunCyra Apex Ledger (Year-in-Review)** is a personalized, high-performance retrospective delivered at the close of every competitive calendar season:
- **Zero Cartoon Clutter:** Clean, obsidian-grounded telemetry featuring tabular monospace figures, 3D radar topography, and gold laurel wreaths.
- **Biomechanical & Olympic Science:** Celebrates sub-millisecond sprint improvements, World Athletics scoring points, circadian recovery adherence, and territorial track dominance.
- **Sovereign Local-First Privacy:** 100% of metrics, calculations, and story cards are compiled locally from the on-device database. Biometric records never touch third-party cloud servers.
- **Viral Social Sharing:** Exportable 1080×1920 Story cards equipped with platform safe zones, dynamic branding, and cryptographically verifiable QR deep links.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ RUNCYRA APEX LEDGER – 7-CHAPTER STORYTELLING FLOW                           │
├───────┬─────────────────────────────┬───────────────────┬───────────────────┤
│ Chap. │ Focus Domain                │ Highlight Metric  │ Graphic Element   │
├───────┼─────────────────────────────┼───────────────────┼───────────────────┤
│ 01    │ Annual Volume & Output      │ 2,842.6 KM / 348H │ Receding Tracks   │
│ 02    │ Personal Bests & Laurels    │ 14 New PRs (-4.8s)│ Gold Laurel Crest │
│ 03    │ Consistency & Grit Streak   │ 64-Day Streak     │ 365-Day Heatmap   │
│ 04    │ Discipline Specialization   │ 100m Sprint Focus │ Sprinter Kinetic  │
│ 05    │ Territory Conquest Domain   │ 38 Sectors Won    │ 3D Hex Radar Mesh │
│ 06    │ Biometric Readiness & HRV   │ 88.6% Recovery    │ Circadian Gauge   │
│ 07    │ Grand Apex Persona & Badge  │ "Supersonic Sov." │ QR Deep Link Card │
└───────┴─────────────────────────────┴───────────────────┴───────────────────┘
```

---

## 2. Interactive Storytelling Architecture & UX Mechanics

The Year-in-Review experience lives within `ReviewStoryScreen`—a full-bleed modal viewer modeled after the Olympic podium ceremony:

### 2.1 Navigation & Gesture System
1. **Segmented Progress Bar (Top Safe Area):** 7 progress ticks at $Y = 60\text{ px}$. Each segment fills linearly over **15.00 seconds** (`AppMotion.durations.story`).
2. **Tap Left ($X < 35\%$ screen width):** Instantly navigates to the previous card (`AppCurves.standard`, 220ms).
3. **Tap Right ($X > 65\%$ screen width):** Advances to the next card.
4. **Touch-and-Hold (Long Press anywhere):**
   - Pauses the 15-second progress timer immediately.
   - Fades out interactive buttons and header chrome to $20\%$ opacity (`AppMotion.fast`, 120ms).
   - Allows deep visual inspection of tabular telemetry without auto-advancing.
   - Triggers subtle tactile haptic confirmation (`HapticFeedback.selectionClick()`).
5. **Swipe Up (Vertical Drag $\ge 48\text{ dp}$):** Opens the native Social Share Sheet or Instagram Stories export tray for the currently active card.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ IN-APP STORYTELLER INTERACTIVE TIMELINE                                     │
├─────────────────────────────────────────────────────────────────────────────┤
│ [────] [────] [████] [    ] [    ] [    ] [    ]   <-- 7-Segment Progress Bar │
│ [R] RUNCYRA APEX LEDGER                  [ 2026 WRAPPED ]                   │
│                                                                             │
│                                                                             │
│   [ TAP LEFT ]          [ TOUCH & HOLD ]              [ TAP RIGHT ]         │
│   (Previous)             (Pause Timer)                   (Next)             │
│                                                                             │
│                                                                             │
│                  [ ▲ SWIPE UP: SHARE APEX CARD ➔ ]                          │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 2.2 Deep Link Specification
RunCyra implements comprehensive URL scheme routing for the Year-in-Review:
- **Global Annual Review:** `runcyra://review/<year>` (e.g. `runcyra://review/2026`)
- **Direct Chapter Links:**
  - Volume: `runcyra://review/<year>/volume`
  - Records: `runcyra://review/<year>/records`
  - Streak: `runcyra://review/<year>/streak`
  - Discipline: `runcyra://review/<year>/discipline`
  - Territory: `runcyra://review/<year>/territory`
  - Biometrics: `runcyra://review/<year>/biometrics`
  - Persona Badge: `runcyra://review/<year>/badge`

When opened via deep link, the application directly launches `ReviewStoryScreen` initialized at the targeted chapter, allowing athletes to share specific milestones with friends.

---

## 3. The 7-Chapter Storytelling Breakdown

### Chapter 01: Annual Volume & Distance Conquest
- **Asset Keyframe:** [`brand/year-in-review/review_card_01_annual_volume.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/year-in-review/review_card_01_annual_volume.svg)
- **Narrative Arc:** Establishes the colossal scale of the athlete's annual work output.
- **Key Metrics:**
  - Total Distance: `2,842.6 KM` (equiv. to 67.3 Olympic Marathons).
  - Active Time in Motion: `348 Hours 20 Minutes` (+24% year-over-year).
  - Sessions Logged: `284 Workouts` (avg 5.4 sessions/week).
  - Vertical Elevation Climbed: `+24,850 M` (2.8x Mt. Everest).
  - Metabolic Output: `284,410 KCAL` (Top 2% globally).
- **Audio & Haptic Cue:** Low synthetic heartbeat accelerating into a deep sub-bass pulse (`HapticFeedback.mediumImpact()`).

---

### Chapter 02: Personal Best Hall of Fame
- **Asset Keyframe:** [`brand/year-in-review/review_card_02_personal_bests.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/year-in-review/review_card_02_personal_bests.svg)
- **Narrative Arc:** The emotional high of the season—celebrating speed records shattered under World Athletics rules.
- **Key Metrics:**
  - All-Time Records Obliterated: `14 NEW PRS`.
  - Cumulative Time Shaved: `-4.82 SECONDS`.
  - Highlight 100m Sprint: `00:09.58 (-0.48s)` on Jul 14 (Wind: +1.4 m/s).
  - Highlight 200m Sprint: `00:19.82 (-0.32s)` on Aug 22.
  - Highlight 400m Stagger: `00:44.92 (-0.64s)` on Sep 18.
  - Classification: `WORLD ATHLETICS CLASS A ELITE` (Top 0.2%).
- **Audio & Haptic Cue:** Golden laurel spring burst chime with double heavy impact (`HapticFeedback.heavyImpact()`).

---

### Chapter 03: Consistency & The Sovereign Streak
- **Asset Keyframe:** [`brand/year-in-review/review_card_03_training_streaks.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/year-in-review/review_card_03_training_streaks.svg)
- **Narrative Arc:** Grit over glory. Proves that elite performance is built on daily, unyielding discipline.
- **Key Metrics:**
  - Longest Active Streak: `64 CONSECUTIVE DAYS` (May 12 – Jul 15).
  - Annual Training Density: `284 OF 365 DAYS ACTIVE (77.8%)`.
  - Training Plan Adherence: `92.4% COMPLIANCE`.
  - Chronotype: `DAWN WARRIOR` (72.4% workouts completed before 08:30 AM).
  - Activity Heatmap: 365-day color-coded matrix showcasing density of speed, aerobic, and PR sessions.
- **Audio & Haptic Cue:** Crackling flame sound effect with high-frequency tactile flutter (`HapticFeedback.selectionClick()`).

---

### Chapter 04: Discipline Mastery & Specialization
- **Asset Keyframe:** [`brand/year-in-review/review_card_04_top_discipline.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/year-in-review/review_card_04_top_discipline.svg)
- **Narrative Arc:** Pinpoints the athlete's primary competitive identity across the 26 track and field events.
- **Key Metrics:**
  - Primary Discipline: `100M SPRINT` (62.4% volume, 1,774 km).
  - Secondary Events: 200m Bend (22.1%), 110m High Hurdles (10.5%), Long Jump (5.0%).
  - World Athletics Scoring Points: `1,284 WA POINTS` (Olympic Trials Selection grade).
  - Peak Ground Velocity: `11.64 M/S` (41.9 KM/H).
  - Ground Contact Time: `108 MS` (-14ms improvement).
- **Audio & Haptic Cue:** Starter pistol acoustic crack followed by high-speed laser wind shear.

---

### Chapter 05: Territory Conquest & Topographic Domain
- **Asset Keyframe:** [`brand/year-in-review/review_card_05_territory_conquest.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/year-in-review/review_card_05_territory_conquest.svg)
- **Narrative Arc:** The athlete's territorial footprint across physical stadiums and regional running segments.
- **Key Metrics:**
  - Stadium Sectors Captured: `38 SECTORS DOMINATED`.
  - Regional Crowns Held: `14 COURSE RECORDS`.
  - Top Venue: `EMIL ZÁTOPEK STADIUM (84.2% DOMINANCE, 1,420 LAPS)`.
  - Crown Defense: `28 CONSECUTIVE WEEKS AT #1`.
  - Longest GPS Circuit: `21.42 KM (METRIC HALF LOOP, 01:22:14)`.
  - Club Contribution: `482 POINTS TO SOVEREIGN PRAGUE TRACK CLUB`.
- **Audio & Haptic Cue:** Resonant radar sonar ping with territorial latch impulse.

---

### Chapter 06: Biometric Mastery & Circadian Readiness
- **Asset Keyframe:** [`brand/year-in-review/review_card_06_biometric_readiness.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/year-in-review/review_card_06_biometric_readiness.svg)
- **Narrative Arc:** True champions prioritize recovery. Highlights autonomic nervous system adaptations and longevity.
- **Key Metrics:**
  - Average Annual Recovery Score: `88.6% READINESS` (324 days in Zone A).
  - Resting Heart Rate Baseline: `42 BPM` (Athletic Bradycardia).
  - Overnight HRV Peak: `94 MS RMSSD` (+18% year-over-year).
  - Recovery Lab Sessions: `142 CRYO & SAUNA PROTOCOLS`.
  - Average Sleep Duration: `8H 18M` (94% sleep efficiency).
  - Autonomic Nervous System Parasympathetic Dominance: `94.2%`.
- **Audio & Haptic Cue:** Calm meditative sine tone with rhythmic resting heartbeat (42 BPM).

---

### Chapter 07: The Grand Apex Persona & Annual Badge
- **Asset Keyframe:** [`brand/year-in-review/review_card_07_apex_persona.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/year-in-review/review_card_07_apex_persona.svg)
- **Narrative Arc:** The culminating finale. Synthesizes 365 days of telemetry into a singular sovereign archetype.
- **Key Elements:**
  - Athlete Archetype: `SUPERSONIC SOVEREIGN` (Top 0.2% sprint neuromuscular speed globally).
  - Quad Metric Summary: `2,842.6 KM • 14 PRS • 64D STREAK • 1,284 WA PTS`.
  - Cryptographic Verification: Sealed locally in sovereign on-device vault.
  - Interactive Scannable QR Code: Resolves to `runcyra://review/2026`.
  - Grand Action CTA: `SHARE FULL 2026 APEX LEDGER ➔`.
- **Audio & Haptic Cue:** Full orchestral crescendo resolving into pristine silence.

---

## 4. Bilingual Copy Matrix & ARB Keys

In adherence to the **English-First** architecture, all strings have canonical English defaults and Czech translations for `app_cs.arb`:

| Context / Key | English Canonical Text | Český překlad (`app_cs.arb`) |
| :--- | :--- | :--- |
| `reviewHeaderTitle` | **RUNCYRA APEX LEDGER** | **RUNCYRA VÝROČNÍ PŘEHLED** |
| `reviewHeaderBadge` | **2026 ANNUAL WRAPPED** | **ROČNÍ PŘEHLED 2026** |
| `reviewVolumeTitle` | **YOU CONQUERED THE CONTINENT** | **OVLÁDLI JSTE KONTINENT** |
| `reviewVolumeSub` | Total athletic output logged across all 26 disciplines in 2026 | Celkový atletický výkon zaznamenaný ve 26 disciplínách |
| `reviewVolumeDistance`| **2,842.6 KILOMETERS LOGGED** | **2 842,6 NAZÁVODĚNÝCH KILOMETRŮ** |
| `reviewRecordsTitle` | **YOU SHATTERED YOUR APEX** | **PŘEKONALI JSTE SVŮJ VRCHOL** |
| `reviewRecordsCount` | **14 ALL-TIME PERSONAL RECORDS** | **14 NOVÝCH OSOBNÍCH REKORDŮ** |
| `reviewStreakTitle` | **UNBREAKABLE RELENTLESS DISCIPLINE** | **NEZLOMNÁ TRÉNINKOVÁ DISCIPLÍNA** |
| `reviewStreakCount` | **64 CONSECUTIVE DAYS IN MOTION** | **64 DNŮ V ŘADĚ BEZ PŘERUŠENÍ** |
| `reviewDisciplineTitle`| **SUPERSONIC SPECIALIZATION** | **SUPERSONICKÁ SPECIALIZACE** |
| `reviewDisciplineTop` | **100M SPRINT // 1,284 WA POINTS** | **100M SPRINT // 1 284 BODŮ WA** |
| `reviewTerritoryTitle`| **YOU REWROTE THE REGIONAL MAP** | **PŘEKRESLILI JSTE MAPU REGIONU** |
| `reviewTerritoryCount`| **38 STADIUM SECTORS CLAIMED** | **38 OVLÁDNUTÝCH SEKTORŮ STADIONU** |
| `reviewBiometricsTitle`| **PRIME PHYSIOLOGICAL ENGINE** | **DOKONALÝ FYZIOLOGICKÝ MOTOR** |
| `reviewBiometricsScore`| **88.6% ANNUAL READINESS AVERAGE** | **88,6 % PRŮMĚRNÁ ROČNÍ PŘIPRAVENOST** |
| `reviewPersonaTitle` | **YOUR 2026 ATHLETIC ARCHETYPE** | **VÁŠ ATLETICKÝ ARCHETYP PRO ROK 2026** |
| `reviewPersonaBadge` | **SUPERSONIC SOVEREIGN** | **SUPERSONICKÝ SUVERÉN** |
| `reviewShareButton` | **SHARE APEX CARD ➔** | **SDÍLET KARTU PŘEHLEDU ➔** |
| `reviewGrandShare` | **SHARE FULL 2026 APEX LEDGER ➔** | **SDÍLET KOMPLETNÍ ROČNÍ REPORT ➔** |
| `reviewDeepLinkNote` | Scannable QR code links directly to your verified local ledger | Naskenujte QR kód pro zobrazení ověřeného reportu |

---

## 5. Motion Choreography & Transition Matrix (`MOTION_KIT.md`)

```
Curve Token         Flutter Equivalent         Duration   Purpose in Year-in-Review
─────────────────────────────────────────────────────────────────────────────────────────────────────────────
AppCurves.emphasized Curves.easeOutQuint        600 ms     Card entry transition (0.94 -> 1.0 scale + opacity)
AppCurves.springy    Curves.easeOutBack         450 ms     Personal Best gold laurels & medal slam pop
AppCurves.standard   Curves.easeOutCubic        220 ms     Story segment tick advance & tap navigation
AppMotion.count      Curves.easeOutCubic        900 ms     Tabular ticker counting up (0 -> 2,842.6 km)
AppMotion.stagger    N/A                         55 ms     Per-item reveal in 365-day activity heatmap
```

### 5.1 Card-to-Card Transition Physics
- **Incoming Slide:** Translates from `Offset(0.04, 0.0)` with subtle $2^\circ$ 3D yaw tilt, fading from `0.0` to `1.0` over 600ms via `AppCurves.emphasized`.
- **Outgoing Slide:** Fades from `1.0` to `0.0` with $-0.02$ translation over 300ms.
- **Tabular Counters:** Split seconds and kilometer digits count up smoothly using tabular monospace figures in `Barlow Condensed`, preventing layout shifts.
- **Reduced Motion:** When `MediaQuery.maybeDisableAnimationsOf(context)` is active, all 3D tilts and count-up tickers resolve instantly to final states.

---

## 6. Social Sharing & Platform Export (`SOCIAL_SHARE_KIT.md`)

### 6.1 Safe Zone Boundaries (1080×1920 px Canvas)
- **Top Safe Zone (0 – 150 px):** Reserved for Instagram / TikTok story progress bars, account avatars, and close buttons. No essential statistics placed here.
- **Bottom Safe Zone (1700 – 1920 px):** Reserved for Instagram story reply fields, stickers, and home indicator swipe bars. Contains only subtle verification footnotes.
- **Central Action Canvas (150 – 1700 px):** Contains all primary metrics, cards, charts, and QR codes.

### 6.2 Instant Story Export Controller
```dart
// Native share sheet or Instagram Stories intent
Future<void> shareReviewCard({
  required int chapterIndex,
  required int year,
}) async {
  final imageFile = await ReviewCardRenderer.renderToPng(
    chapterIndex: chapterIndex,
    year: year,
    pixelRatio: 3.0, // 1080x1920 crisp export
  );

  await SocialShareController.shareToStories(
    imageFile: imageFile,
    deepLinkUrl: 'runcyra://review/$year',
    attributionTag: '#RunCyraApexLedger',
  );
}
```

---

## 7. Asset Inventory & Delivery Manifest

All master vector Year-in-Review cards are authored at $1080\times 1920\text{ px}$ in SVG and mirrored across canonical brand paths:

```
design-system/runcyra-athletics/brand/year-in-review/
├── review_card_01_annual_volume.svg      [Chapter 01: 2,842.6 KM, 348 Hours, 24k Vert]
├── review_card_02_personal_bests.svg     [Chapter 02: 14 New PRs, Gold Laurels, Splits]
├── review_card_03_training_streaks.svg    [Chapter 03: 64-Day Streak, 365-Day Activity Grid]
├── review_card_04_top_discipline.svg     [Chapter 04: 100m Sprint Focus, 1,284 WA Points]
├── review_card_05_territory_conquest.svg [Chapter 05: 38 Sectors Claimed, Zátopek Arena]
├── review_card_06_biometric_readiness.svg[Chapter 06: 88.6% Recovery, 42 BPM Resting HR]
└── review_card_07_apex_persona.svg       [Chapter 07: Supersonic Sovereign, QR Deep Link]
```

*(Canonical assets stored in `design-system/runcyra-athletics/brand/year-in-review/`.)*
