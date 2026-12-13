# RunCyra Athletics – Empty & Error States Kit
## Visual Specifications, Bilingual Copy Matrix, Resilient State Patterns & Architecture

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `design-system/runcyra-athletics/tokens.json`, `MASTER.md`, `MOTION_KIT.md`, `DARK_MODE_KIT.md`  
> **Audited Baseline:** Resolves 23 unstyled `CircularProgressIndicator` instances and 36 missing state handlers from [`../../docs/DESIGN_IMPLEMENTATION_AUDIT.md`](../../docs/DESIGN_IMPLEMENTATION_AUDIT.md).  
> **Implementation Checklist:** See [`../../docs/EMPTY_ERROR_STATES_CHECKLIST.md`](../../docs/EMPTY_ERROR_STATES_CHECKLIST.md).  
> **Language Standard:** English-First (Mandatory canonical default) with complete Czech translations for `app_cs.arb`.  
> **Target Scope:** All 36 Core Application Screens  

---

## 1. Executive Summary & Design System Rationale

In Olympic sports science and cybernetic tracking, user state transitions are critical trust anchors. When a screen is blank, network packets drop, GPS reception degrades, or a sensor disconnects, raw system defaults (such as unstyled spinners, blank black canvases, or generic red crash text) break user immersion and destroy athletic credibility.

The **Cyber-Athletics Luxury Empty & Error States Kit** establishes a deterministic, resilient, and visually inspiring state framework across four core components:

1. **`CyraEmptyState`:** Celebrates fresh starts and rest cycles. Delivers zero-guilt, kinetic motivation paired with a prominent primary Call-to-Action (CTA) and handcrafted vector illustrations.
2. **`CyraErrorState`:** Replaces unhandled exceptions and silent failures with transparent diagnostics, offline awareness, and an explicit, tactile **Retry Action Button** with automatic haptic feedback.
3. **`CyraProgress` (Linear & Radial):** Replaces raw, unstyled `CircularProgressIndicator` instances with branded neon cyan glow loops, athletic split-gauge rings, and progress bars.
4. **`CyraSkeleton`:** Eliminates Cumulative Layout Shift (CLS) and blank loading pauses by rendering shimmering obsidian/glass silhouette placeholders matching exact card geometries.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ RUN CYRA STATE ARCHITECTURE PILLARS                                         │
├─────────────────────┬─────────────────────┬───────────────────┬─────────────┤
│ 1. EMPTY DATA       │ 2. ERROR & NETWORK  │ 3. OFFLINE VAULT  │ 4. LOADING  │
├─────────────────────┼─────────────────────┼───────────────────┼─────────────┤
│ Zero-Guilt Tone     │ Diagnostic Code     │ Sovereign Offline │ CyraSkeleton│
│ Motivational CTA    │ Tactile Retry Button│ Local Vault Active│ No Layout   │
│ Vector SVG Artwork  │ Haptic Impulse      │ Auto Sync Queue   │ Shift (CLS) │
└─────────────────────┴─────────────────────┴───────────────────┴─────────────┘
```

---

## 2. Visual Specification (Cyber-Athletics Luxury)

All state components inherit the foundational design tokens from `tokens.json` and `MASTER.md`:

### 2.1 Container Architecture & Geometry

```
┌───────────────────────────────────────────────────────────────┐
│                    CYRA STATE CONTAINER                       │
│                                                               │
│   ┌───────────────────────────────────────────────────────┐   │
│   │                 VECTOR SVG ARTWORK                    │   │
│   │               (360x260 Scalable Vector)               │   │
│   │          Discipline Ambient Glow & Halo Ring          │   │
│   └───────────────────────────────────────────────────────┘   │
│                                                               │
│                     TITLE (Outfit Bold)                       │
│             e.g. "SECTOR MAP DORMANT // UNCLAIMED"            │
│                                                               │
│               DESCRIPTION / REASONING (Outfit Regular)        │
│          "No territorial sectors claimed in your vicinity.    │
│           Step onto the track and log a sprint to capture."   │
│                                                               │
│   ┌───────────────────────────────────────────────────────┐   │
│   │ [!] ERR_GPS_TIMEOUT_408 (Barlow Eyebrow Pill)         │   │  <- Error only
│   └───────────────────────────────────────────────────────┘   │
│                                                               │
│   ┌───────────────────────────────────────────────────────┐   │
│   │   [ PRIMARY ACTION / RETRY BUTTON ] (CyraButton)      │   │
│   └───────────────────────────────────────────────────────┘   │
│                                                               │
│         [ Secondary Action / Dismiss / Offline Mode ]         │
└───────────────────────────────────────────────────────────────┘
```

- **Container Constraints:**
  - Standard Mobile: Max width `420 dp`, horizontal padding `32 dp`, vertical padding `40 dp`.
  - Compact / Modal / Card Inset: Max width `320 dp`, horizontal padding `20 dp`, vertical padding `24 dp`.
- **Canvas & Surface:**
  - Dark Mode: Deep obsidian canvas (`#030712`), card base `#070B19` with 1px specular highlight rim `rgba(255, 255, 255, 0.08)`.
  - Light Mode: Porcelain canvas (`#F8FAFC`), pure white card `#FFFFFF` with slate border `#E2E8F0` and diffuse shadow `rgba(15, 23, 42, 0.06)`.
- **Artwork Constraints:**
  - Standard: Max width `320 dp`, max height `230 dp`, aspect ratio `360:260` (~1.38).
  - Compact Inset: Max width `220 dp`, max height `160 dp`.
  - Entrance Animation: Scale `0.94` $\rightarrow$ `1.0` with fade over `400 ms` via `AppCurves.emphasized`.
- **Typography Hierarchy:**
  - State Title: **Outfit Bold (700)**, `20 px` (standard) / `17 px` (compact), line-height `1.3`, tracking `-0.2 px`, text color `--color-text-primary`.
  - State Body: **Outfit Regular (400)**, `14 px` (standard) / `13 px` (compact), line-height `1.5`, text color `--color-text-secondary`.
  - Diagnostic Code Pill: **Barlow Condensed Bold (700)**, `12 px`, uppercase, tracking `1.5 px`.
- **Spacing Scale:**
  - Artwork to Title: `24 dp` (`space.xl`).
  - Title to Body: `10 dp` (`space.xs` + 2).
  - Body to Diagnostic Code: `14 dp` (`space.sm` + 2).
  - Diagnostic Code to Primary CTA: `24 dp` (`space.xl`).
  - Primary CTA to Secondary Action: `12 dp` (`space.sm`).
- **Touch Target Standard:**
  - Primary button height `48 dp`, min touch bounds $\ge 48 \times 48\text{ dp}$.
  - Haptic feedback: `HapticFeedback.selectionClick()` on tap down, `HapticFeedback.mediumImpact()` on retry activation.

---

## 3. Resilient Interaction Patterns

### 3.1 Pattern 1: Retry Pattern (Tactile & Idempotent)
Used in all asynchronous fetch failures (network loss, API error, hardware disconnect, scraping timeout):
- **Tactile Button:** Primary `CyraButton` with explicit icon (`Icons.refresh_rounded`).
- **Idempotency & Debounce:** Tapping `Retry` immediately sets `isRetrying = true` on the button, disabling repeated double-taps for a minimum of `800 ms`.
- **Haptic Feedback:** Triggers `HapticFeedback.mediumImpact()` upon press to communicate physical mechanics.
- **Visual Feedback:** In-flight retry transforms the button into a spinning cyan indicator without resizing the button bounds.
- **Exponential Backoff:** If automated retries run in the background, max 3 attempts at intervals of $1\text{s}$, $3\text{s}$, $7\text{s}$ before halting and awaiting manual user tap.

```dart
// Retry Pattern Implementation Contract
CyraErrorState(
  title: 'Uplink Offline // Vault Active',
  message: 'Server communication interrupted. Offline telemetry is active and locally protected.',
  variant: CyraErrorVariant.networkOffline,
  errorCode: 'ERR_UPLINK_TIMEOUT_504',
  retryLabel: 'Retry Uplink',
  isRetrying: _isRetrying,
  onRetry: () async {
    setState(() => _isRetrying = true);
    await _repository.refetch();
    if (mounted) setState(() => _isRetrying = false);
  },
);
```

### 3.2 Pattern 2: Sovereign Offline Pattern (Local Vault Guarantee)
RunCyra operates as a **100% Sovereign Offline-First Application**:
- **Offline Detection:** Actively listens to `ConnectivityResult` streams and socket heartbeat failures.
- **Zero Data Loss Promise:** When offline, activities, splits, GPS breadcrumbs, and food logs are written immediately to local encrypted SQLite storage (`CyraVault`).
- **Visual Assurance:** The state uses `error_network_offline.svg` showing a green/cyan cryptographic vault shield.
- **Status Toast / Pill:** A persistent, non-intrusive HUD pill: `OFFLINE MODE // 4 SESSIONS QUEUED FOR SYNC`.
- **Auto-Sync on Reconnect:** When the network restores, queued entries sync automatically in the background with a subtle haptic notification (`selectionClick`).

### 3.3 Pattern 3: Network / Server Error Pattern
Separates actionable user issues from system exceptions:
- **Client Errors (4xx, Permissions):** Guide the user to resolve the blocker (e.g., "Enable Location Permissions in Settings" with a direct deep-link button).
- **Transport / Timeout (504, Socket Drop):** Explain that the local buffer is safe and offer an immediate retry.
- **Server Internal (5xx):** Display structured diagnostic code (`ERR_SYNC_GATEWAY_502`) and provide a fallback "Continue in Offline Mode" button.

### 3.4 Pattern 4: Empty Data Pattern (Zero-Guilt & Motivational)
Empty states must **never** make the athlete feel guilty, incompetent, or punished:
- **Rest & Recovery Framing:** An empty today schedule is framed as "Active Recovery" or "Lanes Clear For Action", not "You missed your workouts".
- **Action-Oriented Primary CTA:** Always provide a single prominent next action: `Log First Workout`, `Scan Nearby Tracks`, `Calibrate First Meal`.
- **Filter-Reset Fallback:** When a list is empty due to active filters or search terms (e.g. rankings or social feed), display a secondary button: `Clear All Filters`.

### 3.5 Pattern 5: Loading & Shimmer Skeleton Pattern
Replaces all 23 raw `CircularProgressIndicator` instances:
- **Skeleton Mirroring:** Render placeholder silhouettes with exact card padding, border radii, and dimensions to prevent layout shifts.
- **Kinetic Shimmer Sweep:** 1400ms linear 20° diagonal gradient sweep across `#070B19` $\rightarrow$ `#1E293B` (Dark Mode) or `#F1F5F9` $\rightarrow$ `#E2E8F0` (Light Mode).
- **Loading Gauge:** For long calculations (route generation, biometric analysis), use `CyraProgress.spinner` with an athletic uppercase telemetry label (e.g., `CALCULATING LACTIC THRESHOLD...`).

---

## 4. Master Vector Illustration Asset Suite (`brand/illustrations/states/`)

All 9 official state illustrations are stored in `design-system/runcyra-athletics/brand/illustrations/states/` (and mirrored in `design-system/brand/illustrations/states/`):

| Asset Filename | ViewBox | Accent Tokens | Semantic Binding | Visual Metaphor |
|---|---|---|---|---|
| `empty_today_schedule.svg` | `0 0 360 260` | Emerald Mint (`#34D399`) & Laser Cyan (`#39E9FF`) | `TodayScreen`, `RestDayView` | Rejuvenation pod, celestial track arch, calm HRV sine wave. Signifies active rest and zero guilt. |
| `empty_training_log.svg` | `0 0 360 260` | Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`) | `TrainingScreen`, `ActivityHistoryScreen` | Tartan track starting blocks, laser alignment beam, chronometer reticle, thrust chevron. |
| `empty_map_conquest.svg` | `0 0 360 260` | Laser Cyan (`#39E9FF`) & Royal Blue (`#3778FF`) | `MapScreen`, `TurfConquestScreen` | Isometric 3D radar topography, sweeping scan cone, unclaimed hexagonal nodes, GPS beacon. |
| `empty_stats_analytics.svg` | `0 0 360 260` | Laser Cyan (`#39E9FF`) & Emerald Mint (`#34D399`) | `PersonalBestsScreen`, `AnalyticsScreen` | Clean baseline oscilloscope, floating pace/distance HUD tags, sensor calibration reticle. |
| `empty_social_leaderboard.svg` | `0 0 360 260` | Olympic Gold (`#F59E0B`) & Slate (`#94A3B8`) | `LeaderboardScreen`, `SocialFeedScreen` | Stepped Olympic podium pedestals (1-2-3), golden laurel crown, searching holographic scan rays. |
| `error_network_offline.svg` | `0 0 360 260` | Neon Crimson (`#FF4D6A`) & Laser Cyan (`#39E9FF`) | Global Network Failure, Feed Sync | Disconnected satellite dish, fragmented signal waves, local offline security vault shield. |
| `error_gps_signal.svg` | `0 0 360 260` | Amber Alert (`#FBBF24`) & Neon Crimson (`#FF3E55`) | GPS Tracking, Map Navigation | Satellite orbital body, disconnected beam rays, searching geo-pin reticle with caution pulse. |
| `error_hardware_sensor.svg` | `0 0 360 260` | Neon Crimson (`#FF4D6A`) & Laser Cyan (`#39E9FF`) | Heart Rate Strap, BLE Stride Pod | Athletic sensor chest strap pod, broken ECG rhythm wave, wireless pairing failure arcs. |
| `error_generic_failure.svg` | `0 0 360 260` | Neon Crimson (`#FF4D6A`) & Amber (`#F59E0B`) | System Crash, Cloud Sync, Vault Error | Fractured cyber hexagonal shield core, warning diamond, circular retry loop arrows. |

---

## 5. Complete Bilingual Copywriting Matrix (EN-First + CS)

In strict accordance with the **English-First Technical Mandate**, all English strings serve as canonical keys and default UI values. Czech translations are provided for `app_cs.arb`.

### 5.1 Core Hubs & Training

| State ID | English Title (Default) | English Message | English CTA | Czech Title (`app_cs.arb`) | Czech Message | Czech CTA |
|---|---|---|---|---|---|---|
| `today_schedule_empty` | **Schedule Clear // Rest Mode** | Your training ledger is clear today. Rest, recover, or initiate an ad-hoc session. | **Start Quick Workout** | **Rozvrh volný // Režim regenerace** | Dnes nemáte naplánovaný žádný trénink. Regenerujte nebo spusťte rychlý trénink. | **Spustit rychlý trénink** |
| `today_readiness_error` | **Biometric Telemetry Unavailable** | Unable to compute today's readiness score. Sensor cache or sleep data missing. | **Recalculate Readiness** | **Biometrická data nedostupná** | Nelze spočítat skóre připravenosti. Chybí data o spánku či ze senzorů. | **Přepočítat připravenost** |
| `training_log_empty` | **Track Lanes Clear // Ready** | No recorded workouts found. Strap on your spikes and log your first track split. | **Record New Session** | **Dráha je volná // Připraveno** | Zatím žádné zaznamenané tréninky. Obujte tretry a zaznamenejte svůj první mezičas. | **Zaznamenat trénink** |
| `training_plan_empty` | **No Adaptive Plan Active** | You currently have no target season plan. Select a discipline to generate your microcycle. | **Create Training Plan** | **Žádný aktivní tréninkový plán** | Nemáte nastavený žádný sezónní plán. Vyberte disciplínu a vygenerujte mikrocyklus. | **Vytvořit tréninkový plán** |
| `training_calendar_empty` | **No Sessions On This Date** | Zero activities logged or scheduled for this calendar date. | **Schedule Session** | **Žádný trénink v tento den** | Pro tento kalendářní den nejsou naplánovány ani zaznamenány žádné aktivity. | **Naplánovat trénink** |
| `activity_detail_error` | **Session Telemetry Corrupted** | Failed to parse raw GPS breadcrumbs or sensor stream for this workout. | **Reload Workout Data** | **Data tréninku poškozena** | Nepodařilo se načíst GPS záznam nebo data ze senzorů pro tento trénink. | **Znovu načíst data** |

### 5.2 Map, Navigation & Turf Conquest

| State ID | English Title (Default) | English Message | English CTA | Czech Title (`app_cs.arb`) | Czech Message | Czech CTA |
|---|---|---|---|---|---|---|
| `map_conquest_empty` | **Sector Map Dormant** | No territorial sectors claimed in this quadrant. Step outside to capture turf. | **Scan Nearby Tracks** | **Sektorová mapa neaktivní** | V tomto kvadrantu zatím nemáte obsazené žádné sektory. Vyrazte na dráhu. | **Skenovat okolní dráhy** |
| `map_gps_permission_error` | **Location Services Required** | Precision GPS tracking is disabled. Enable location access to map workouts. | **Open System Settings** | **Vyžadován přístup k poloze** | Přesné GPS sledování je vypnuto. Povolte přístup k poloze pro záznam trasy. | **Otevřít nastavení** |
| `map_gps_signal_error` | **GPS Telemetry Lost** | Satellite positioning degraded or unavailable. Move away from tall structures. | **Calibrate GPS / Retry** | **GPS signál ztracen** | Satelitní signál je slabý nebo nedostupný. Přesuňte se pod otevřené nebe. | **Kalibrovat GPS / Zkusit** |
| `route_planner_empty` | **No Generated Routes** | Define distance and elevation targets to generate an AI shoewise route. | **Generate Route** | **Žádné vygenerované trasy** | Zadejte cílovou vzdálenost a profil pro vygenerování trasy dle obuvi. | **Vygenerovat trasu** |

### 5.3 Nutrition & Metabolic Telemetry

| State ID | English Title (Default) | English Message | English CTA | Czech Title (`app_cs.arb`) | Czech Message | Czech CTA |
|---|---|---|---|---|---|---|
| `nutrition_log_empty` | **Fueling Ledger Open** | Zero meals or hydration logged today. Fuel your engine for upcoming track demands. | **Log Meal / Hydration** | **Záznamník výživy prázdný** | Dnes zatím nemáte zaznamenané žádné jídlo ani tekutiny. Doplňte palivo pro výkon. | **Zaznamenat jídlo / vodu** |
| `nutrition_custom_empty` | **Custom Food Vault Empty** | You have not created any custom athletic recipes or meal profiles yet. | **Add Custom Food** | **Vlastní databáze potravin je prázdná** | Zatím jste nevytvořili žádné vlastní sportovní recepty ani potraviny. | **Přidat potravinu** |
| `nutrition_scanner_error` | **Barcode Unrecognized** | Food item not indexed in offline database. Enter macronutrients manually. | **Enter Manually** | **Čárový kód nerozpoznán** | Položka nebyla nalezena v offline databázi. Zadejte živiny ručně. | **Zadat ručně** |
| `glucose_telemetry_empty` | **CGM Sensor Disconnected** | Continuous glucose monitor stream inactive. Connect sensor to track spikes. | **Pair CGM Sensor** | **Senzor glukózy odpojen** | Stream kontinuálního monitoru glukózy není aktivní. Připojte senzor. | **Spárovat senzor CGM** |

### 5.4 Wellness, Physiology & Anatomy

| State ID | English Title (Default) | English Message | English CTA | Czech Title (`app_cs.arb`) | Czech Message | Czech CTA |
|---|---|---|---|---|---|---|
| `wellness_labs_empty` | **Biochemical Lab Clear** | No lab biomarkers or blood test records logged. Upload a panel to track recovery. | **Log Blood Panel** | **Laboratorní data prázdná** | Žádné záznamy krevních testů ani biomarkerů. Nahrajte výsledky pro analýzu. | **Nahrát krevní obraz** |
| `muscle_atlas_empty` | **Muscular System Rested** | Zero acute muscular fatigue detected. All athletic groups ready for high load. | **Log Resistance Workout** | **Svalový systém regenerován** | Nebyla zjištěna žádná akutní svalová únava. Všechny partie jsou připraveny na zátěž. | **Zaznamenat posilování** |
| `sensor_hardware_error` | **Sensor Telemetry Disconnected** | Heart rate monitor or stride pod link dropped. Check Bluetooth pairing. | **Re-scan BLE Sensors** | **Senzor odpojen** | Spojení s hrudním pásem nebo footpodem bylo přerušeno. Zkontrolujte Bluetooth. | **Znovu vyhledat senzory** |

### 5.5 Athletics, Rankings & Competitions

| State ID | English Title (Default) | English Message | English CTA | Czech Title (`app_cs.arb`) | Czech Message | Czech CTA |
|---|---|---|---|---|---|---|
| `rankings_filter_empty` | **No Athletes In Filter** | Zero registered athletes match current nation, age, or discipline parameters. | **Reset Filters** | **Žádní atleti v tomto filtru** | Vybraným parametrům národnosti, věku či disciplíny neodpovídá žádný závodník. | **Obnovit filtry** |
| `leaderboard_empty` | **Podium Uncontested** | No competitor results posted for this heat. Be the first to record a time. | **Post Challenge Split** | **Stupně vítězů jsou prázdné** | Pro tento běh zatím nebyly zaznamenány žádné výsledky. Buďte první na čele. | **Zaznamenat čas** |
| `watchlist_empty` | **Watchlist Radar Clear** | You are not tracking any athletes. Star top competitors to follow their splits. | **Search Athletes** | **Radar sledování prázdný** | Nesledujete žádné atlety. Přidejte si soupeře do oblíbených pro sledování výsledků. | **Vyhledat atlety** |
| `meet_radar_empty` | **No Track Meets In Radius** | Zero World Athletics certified meets detected within your current geographic radius. | **Expand Search Radius** | **Žádné mítinky v okolí** | V zadaném okruhu nebyly nalezeny žádné oficiální atletické mítinky. | **Rozšířit okruh hledání** |

### 5.6 Game Mode, Shop & Achievements

| State ID | English Title (Default) | English Message | English CTA | Czech Title (`app_cs.arb`) | Czech Message | Czech CTA |
|---|---|---|---|---|---|---|
| `equipment_shop_empty` | **Spikes Locker Full** | All available spikes and athletic gear for your tier are already unlocked. | **View Gear Inventory** | **Všechny tretry odemčeny** | Veškeré dostupné vybavení a tretry pro vaši úroveň již máte ve výbavě. | **Zobrazit inventář** |
| `daily_challenges_empty` | **Daily Challenges Conquered** | All active athletic bounties completed for today. New challenges refresh at 00:00. | **Review Season Progress** | **Denní výzvy splněny** | Všechny dnešní atletické výzvy jsou hotové. Nové výzvy se odemknou o půlnoci. | **Zobrazit sezónní postup** |
| `achievements_locked_empty`| **Zero Medals Claimed** | Start your Olympic campaign to unlock discipline medals and trophies. | **Start Career Trial** | **Zatím žádné medaile** | Zahajte svou olympijskou kampaň a začněte sbírat medaile a trofeje. | **Zahájit kariéru** |

### 5.7 Social & Community

| State ID | English Title (Default) | English Message | English CTA | Czech Title (`app_cs.arb`) | Czech Message | Czech CTA |
|---|---|---|---|---|---|---|
| `social_feed_empty` | **Club Activity Silent** | None of your club teammates have posted workouts yet. Share your split to spark the feed. | **Share Workout Result** | **V klubu je zatím klid** | Žádný ze spoluhráčů z klubu zatím nepřidal aktivitu. Buďte první a sdílejte svůj čas. | **Sdílet výsledek** |
| `social_feed_error` | **Social Uplink Disconnected** | Unable to sync community workout feed. Check connection or view local ledger. | **Retry Sync** | **Sociální kanál offline** | Nepodařilo se načíst klubový přehled aktivit. Zkontrolujte připojení. | **Zkusit znovu** |

### 5.8 System, Network & Vault Errors

| State ID | English Title (Default) | English Message | English CTA | Czech Title (`app_cs.arb`) | Czech Message | Czech CTA |
|---|---|---|---|---|---|---|
| `error_network_offline` | **Uplink Offline // Vault Active** | Server communication interrupted. Offline telemetry is active and locally protected. | **Retry Connection** | **Uplink offline // Lokální trezor aktivní** | Spojení se serverem přerušeno. Data se bezpečně ukládají v lokálním trezoru. | **Zkusit znovu** |
| `error_generic_failure` | **System Telemetry Interrupted** | An unexpected error prevented state sync. Diagnostic code recorded. | **Retry Synchronization** | **Systémová chyba telemetrie** | Došlo k neočekávané chybě synchronizace. Diagnostický kód byl zaznamenán. | **Znovu synchronizovat** |
| `error_vault_corrupted` | **Local Vault Integrity Alert** | Cryptographic checksum mismatch on local database. Restoring from safe snapshot. | **Restore Snapshot** | **Chyba integrity trezoru** | Kontrolní součet lokální databáze nesouhlasí. Obnovuji z bezpečného snapshotu. | **Obnovit snapshot** |

---

## 6. Technical Component Specification (Flutter API)

Engineers must use the standardized widgets from `lib/widgets/cyra/`:

### 6.1 `CyraEmptyState` Widget API

```dart
class CyraEmptyState extends StatelessWidget {
  const CyraEmptyState({
    super.key,
    required this.title,
    required this.message,
    required this.primaryActionLabel,
    required this.onPrimaryAction,
    this.variant = CyraEmptyVariant.todaySchedule,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.customSvgAsset,
    this.compact = false,
  });

  final String title;
  final String message;
  final String primaryActionLabel;
  final VoidCallback onPrimaryAction;
  final CyraEmptyVariant variant;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final String? customSvgAsset;
  final bool compact;
}
```

### 6.2 `CyraErrorState` Widget API

```dart
class CyraErrorState extends StatelessWidget {
  const CyraErrorState({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
    this.variant = CyraErrorVariant.genericFailure,
    this.errorCode,
    this.retryLabel = 'Retry Connection',
    this.secondaryLabel,
    this.onSecondaryAction,
    this.isRetrying = false,
    this.compact = false,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;
  final CyraErrorVariant variant;
  final String? errorCode;
  final String retryLabel;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryAction;
  final bool isRetrying;
  final bool compact;
}
```

### 6.3 `CyraProgress` Suite API

```dart
class CyraProgress {
  /// Branded neon cyan circular loader with soft glow
  static Widget spinner({Color? accent, double size = 36, String? label});

  /// Linear telemetry progress bar with active head
  static Widget bar({required double progress, String? label, Color? accent});

  /// Full-card or full-list shimmering skeleton placeholders
  static Widget skeletonCard();
  static Widget skeletonList({int count = 5});
  static Widget skeletonMetricGrid();
  static Widget skeletonMapOverlay();
}
```

---

## 7. QA Acceptance Criteria

Every screen PR must satisfy this 7-point checklist:

- [ ] **Zero Raw Spinners:** 0 instances of unstyled `CircularProgressIndicator`.
- [ ] **Touch Target Ergonomics:** Primary buttons adhere to $\ge 48\times 48\text{ dp}$ touch bounds.
- [ ] **Haptic Latency:** Immediate tactile impulse upon tap (`selectionClick` on down, `mediumImpact` on retry).
- [ ] **WCAG AA Compliance:** All text passes $\ge 4.5:1$ contrast against surface background.
- [ ] **Deterministic Offline Fallback:** Pulling network offline presents `error_network_offline.svg` and reads from cached SQLite database without throwing exceptions.
- [ ] **Dual-Theme Support:** State views adapt cleanly to both **Obsidian Dark** and **Olympic Daylight** per `DARK_MODE_KIT.md`.
- [ ] **Bilingual Validation:** English keys load correctly by default; Czech text loads without truncation or overflow when locale is switched to `cs`.
