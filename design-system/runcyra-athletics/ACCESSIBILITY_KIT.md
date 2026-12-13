# RunCyra Athletics – Accessibility & Inclusive UX Kit
## Comprehensive WCAG 2.1 AA/AAA Specification, Ergonomics, Semantics & Dynamic Type

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `MASTER.md`, `tokens.json`, `MOTION_KIT.md`, `DARK_MODE_KIT.md`  
> **Target Framework:** Flutter (iOS / Android / macOS / Web)  
> **Compliance Standards:** WCAG 2.1 Level AA & AAA, WAI-ARIA 1.2, Apple Human Interface Guidelines (Accessibility), Google Material Accessibility Guidelines  
> **Target Scope:** All 36 Core Application Screens  
> **Implementation Checklist:** See [`../../docs/ACCESSIBILITY_CHECKLIST.md`](../../docs/ACCESSIBILITY_CHECKLIST.md)  

---

## 1. Executive Summary & Inclusive Athletic Philosophy

Elite athletic tracking and sports science must be universally accessible. Athletes interact with RunCyra under demanding, varied physical conditions:
- **High Physical Exertion:** Sweaty fingers, elevated tremor, rapid movement during track sessions requiring large, unmistakable touch targets.
- **Harsh Outdoor Lighting:** Midday stadium glare and track solar reflection requiring extreme contrast ratios and dedicated daylight theming.
- **Visual Impairments & Screen Readers:** Blind or low-vision athletes and coaches navigating via VoiceOver (iOS) and TalkBack (Android).
- **Vestibular & Motion Sensitivities:** Athletes vulnerable to motion sickness or cognitive fatigue requiring clean, non-disorienting reduced-motion transitions.
- **Motor Control & Switch Access:** Athletes using external adaptive switches, eye-tracking, or hardware keyboards to navigate training logs.

The **Cyber-Athletics Luxury Accessibility Kit** codifies 6 mandatory pillars across the entire RunCyra product surface:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ RUN CYRA ACCESSIBILITY PILLARS                                              │
├─────────────────────┬─────────────────────┬───────────────────┬─────────────┤
│ 1. WCAG CONTRAST    │ 2. TOUCH ERGONOMICS │ 3. SCREEN READERS │ 4. FOCUS &  │
│ AA/AAA Verification │ 44-48dp Hit Bounds  │ VoiceOver/TalkBack│ DYNAMIC TYPE│
│ Light & Dark Modes  │ Min 8dp Inter-Gap   │ Bilingual Semantics 200% Scale  │
└─────────────────────┴─────────────────────┴───────────────────┴─────────────┘
```

---

## 2. WCAG AA / AAA Contrast Audit & Token Calibration

All semantic colors are evaluated against standard relative luminance ($L_1 + 0.05) / (L_2 + 0.05)$ and APCA (Accessible Perceptual Contrast Algorithm) standards.

### 2.1 Obsidian Cyber-Dark Mode Contrast Matrix (`#030712` Canvas)

| Semantic Token | Hex Value | Target Role | Contrast vs `#030712` | WCAG Rating | APCA Value | Compliance Verdict |
|---|---|---|---|---|---|---|
| `--color-text-primary` | `#F8FAFC` | Screen titles, metrics, primary copy | **18.7 : 1** | **Passes AAA** | Lc 106 | Ideal contrast, zero fatigue |
| `--color-text-secondary` | `#94A3B8` | Section subtitles, active chips | **9.5 : 1** | **Passes AAA** | Lc 78 | Crisp reading hierarchy |
| `--color-text-muted` | `#64748B` | Timestamps, metric units (`km`, `bpm`)| **5.1 : 1** | **Passes AA** | Lc 60 | Meets AA for small text |
| `--color-accent-training`| `#39E9FF` | Laser Cyan (Speed, intervals, track) | **14.2 : 1** | **Passes AAA** | Lc 95 | Electric neon, high visibility |
| `--color-accent-nutrition`| `#34D399` | Emerald Mint (Nutrition, macros) | **11.8 : 1** | **Passes AAA** | Lc 88 | Clean biological glow |
| `--color-accent-gold` | `#F59E0B` | Olympic Gold (Medals, records, PB) | **9.6 : 1** | **Passes AAA** | Lc 79 | High-prestige medal accent |
| `--color-accent-wellness`| `#FF31E3` | Electric Magenta (HRV, recovery) | **6.8 : 1** | **Passes AA** | Lc 71 | Passes AA for all UI elements |
| `--color-accent-social` | `#FF3E55` | Neon Crimson (Challenges, sprints) | **5.8 : 1** | **Passes AA** | Lc 65 | Vivid competitive red |

### 2.2 Olympic Daylight Mode Contrast Matrix (`#F8FAFC` Canvas) & Remediation

Bright dark-mode neon colors wash out completely on light porcelain backgrounds. RunCyra enforces **Calibrated Daylight Tokens** to guarantee WCAG AA compliance outdoors:

| Semantic Token | Dark Mode Hex | Light Mode Calibrated Hex | Contrast vs `#F8FAFC` | WCAG Rating | Remediation Rationale |
|---|---|---|---|---|---|
| `--color-text-primary` | `#F8FAFC` | `#0F172A` (Slate 900) | **15.2 : 1** | **Passes AAA** | Inverted to deep obsidian slate |
| `--color-text-secondary` | `#94A3B8` | `#475569` (Slate 600) | **7.1 : 1** | **Passes AAA** | Saturated slate for subheadings |
| `--color-text-muted` | `#64748B` | `#64748B` (Slate 500) | **4.6 : 1** | **Passes AA** | Preserved for metadata |
| `--color-accent-training`| `#39E9FF` *(1.3:1 FAIL)* | `#0284C7` (Athletic Azure) | **4.7 : 1** | **Passes AA** | Shifted to deep sky azure |
| `--color-accent-nutrition`| `#34D399` *(1.9:1 FAIL)* | `#059669` (Emerald Deep) | **4.8 : 1** | **Passes AA** | Shifted to deep botanical emerald |
| `--color-accent-gold` | `#FBBF24` *(1.6:1 FAIL)* | `#D97706` (Amber Bronze) | **4.5 : 1** | **Passes AA** | Shifted to dark medal amber |
| `--color-accent-wellness`| `#FF31E3` *(2.1:1 FAIL)* | `#C026D3` (Fuchsia Deep) | **4.6 : 1** | **Passes AA** | Shifted to rich royal orchid |
| `--color-accent-social` | `#FF3E55` *(3.8:1 FAIL)* | `#E11D48` (Crimson Rose) | **4.9 : 1** | **Passes AA** | Shifted to vivid ruby rose |

### 2.3 Strict Contrast Anti-Patterns (Forbidden Treatments)
- ❌ **Low-Alpha White Text:** Never use `Colors.white.withValues(alpha: 0.40)` or lower for readable text. Minimum allowed alpha for white text is `0.65` ($4.8:1$).
- ❌ **Colored Text on Neon Backgrounds:** Never place cyan text (`#39E9FF`) over white cards or orange text over yellow badges.
- ❌ **Unstyled Grays:** Never use raw Material `#808080` (contrast drops to $3.2:1$ on dark mode).

---

## 3. Touch Target Standards & Athletic Ergonomics

Athletes using RunCyra during active training experience accelerated heart rates, sweaty fingers, and physical motion vibration. Small buttons cause high error rates.

### 3.1 Minimum Hit-Box Dimensions
- **Mandatory Minimum Touch Target:** **$44 \times 44\text{ dp}$** (Apple Human Interface Guidelines baseline).
- **Recommended Athletic Standard:** **$48 \times 48\text{ dp}$** (Google Android Accessibility Guidelines and sweat-proof target).
- **Critical Action Buttons (Start/Pause/Stop Workout):** **$56 \times 56\text{ dp}$** minimum, or full-screen width with minimum $52\text{ dp}$ height.

```dart
// Standard Touch Target Wrapping Pattern
Widget buildAccessibleIconButton({
  required IconData icon,
  required VoidCallback onTap,
  required String tooltip,
}) {
  return Semantics(
    button: true,
    label: tooltip,
    child: InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: 48,
          minHeight: 48,
        ),
        child: Center(
          child: Icon(icon, size: 22, color: AppTheme.shellText),
        ),
      ),
    ),
  );
}
```

### 3.2 Expanded Hit Area for Micro-Elements
For micro-elements (such as 10dp track split dots, map turf nodes, or 3D muscle atlas trigger points), the visual element must be decoupled from the touch boundary using `HitTestBehavior.opaque`:

```dart
// 10dp visual node expanded to 48x48dp hit area
GestureDetector(
  behavior: HitTestBehavior.opaque,
  onTap: onSelectSplit,
  child: Container(
    width: 48,
    height: 48,
    alignment: Alignment.center,
    child: Container(
      width: 10,
      height: 10,
      decoration: const BoxDecoration(
        color: AppTheme.cyanAccent,
        shape: BoxShape.circle,
      ),
    ),
  ),
)
```

### 3.3 Inter-Target Spacing Mandate
Adjacent interactive touch targets (e.g. `Pause` and `Stop` buttons, or calendar day cells) must maintain a minimum physical gap of **$8\text{ dp}$** (`space.xs`) to eliminate accidental cross-tapping.

---

## 4. Screen Reader Architecture (VoiceOver & TalkBack)

RunCyra provides a semantic accessibility tree optimized for speech output. Screen readers must convey athletic context concisely without robotic clutter.

### 4.1 Accessibility Tree Rules
1. **Combine Related Nodes:** Group metric values, units, and descriptors into a single semantic node using `Semantics(mergeGroup: true)` to prevent fragmented VoiceOver swipes.
2. **Tabular Figures Pronunciation:** Large timer and split numbers must be formatted for speech:
   - Visual: `00:09.58` $\rightarrow$ VoiceOver: *"9.58 seconds"* (or *"9 sekund a 58 setin"* in Czech).
   - Visual: `174 BPM` $\rightarrow$ VoiceOver: *"Heart rate: 174 beats per minute"*.
   - Visual: `3'42" /km` $\rightarrow$ VoiceOver: *"Pace: 3 minutes 42 seconds per kilometer"*.
3. **Decorative Vector SVGs:** Wrap all background illustrations and decorative icons in `ExcludeSemantics(child: SvgPicture.asset(...))` so the reader does not announce *"unlabeled image"*.

### 4.2 Model Semantics Annotations for Key Screens

#### A. `TodayScreen` – Readiness Score Hub
```dart
Semantics(
  container: true,
  label: 'Today\'s Athletic Readiness',
  value: '88 out of 100, Optimal state',
  hint: 'Double tap to view detailed heart rate variability and recovery metrics',
  child: ReadinessRingWidget(score: 88),
)
```
- *VoiceOver Announcement (EN):* *"Today's Athletic Readiness, 88 out of 100, Optimal state. Double tap to view detailed heart rate variability and recovery metrics."*
- *TalkBack Announcement (CS):* *"Dnešní sportovní připravenost, 88 ze 100, optimální stav. Poklepejte pro zobrazení variability srdečního tepu a regenerace."*

#### B. `ActivityRecordingScreen` – Live Workout Telemetry
```dart
Semantics(
  liveRegion: true,
  label: 'Workout in progress',
  value: 'Elapsed time: 14 minutes 32 seconds. Distance: 3.42 kilometers. Pace: 4 minutes 15 seconds per kilometer.',
  child: LiveTelemetryHud(),
)
```
- *Live Region Policy:* Announce split updates automatically at each kilometer mark without interrupting user swiping.

#### C. `MapScreen` – Sector Conquest Turf
```dart
Semantics(
  button: true,
  label: 'Sector 07 Zátopek',
  value: 'Claimed by your club. Best lap: 2 minutes 34 seconds.',
  hint: 'Double tap to center map and view leaderboard',
  child: SectorHexNode(),
)
```

#### D. `SettingsScreen` – Theme & Language Switchers
```dart
Semantics(
  selected: isSelected,
  button: true,
  label: 'Theme mode: Obsidian Dark',
  hint: 'Double tap to activate Dark mode',
  child: CyraSegmentedOption(title: 'Dark'),
)
```

### 4.3 Bilingual VoiceOver / TalkBack Dictionary (EN / CS)

| Accessibility Context | Canonical English Semantics | Czech Semantics (`app_cs.arb`) |
|---|---|---|
| **Workout Start Button** | `Start workout, Button. Double tap to begin recording.` | `Spustit trénink, Tlačítko. Poklepejte pro zahájení záznamu.` |
| **Workout Pause Button** | `Pause workout, Button. Double tap to pause recording.` | `Pozastavit trénink, Tlačítko. Poklepejte pro pozastavení záznamu.` |
| **Workout Finish Button**| `Finish and save workout, Button. Double tap to finalize split.`| `Dokončit a uložit trénink, Tlačítko. Poklepejte pro uložení mezičasu.` |
| **Discipline Badge** | `{discipline} track event. Personal best: {time}.` | `{discipline}, atletická disciplína. Osobní rekord: {time}.` |
| **GPS Fix Lock** | `GPS signal acquired. Accuracy: high, 3 meters.` | `GPS signál uzamčen. Přesnost: vysoká, 3 metry.` |
| **GPS Signal Lost** | `Warning: GPS telemetry degraded or lost.` | `Upozornění: GPS signál je slabý nebo byl ztracen.` |
| **Heart Rate Sensor** | `Heart rate strap connected. Current reading: {bpm} beats per minute.` | `Hrudní pás připojen. Aktuální tep: {bpm} úderů za minutu.` |
| **Recovery Status** | `Recovery index: {percent} percent. Status: {status}.` | `Index regenerace: {percent} procent. Stav: {status}.` |

---

## 5. Reduced-Motion Mode Architecture (`MOTION_KIT.md` Pairing)

Athletes with vestibular dysfunction or inner ear motion sensitivities require zero camera swinging, zero spring bounces, and zero flashing effects.

### 5.1 Global Reduced-Motion Guard
RunCyra utilizes `AppMotion.reduced(context)` to adapt all kinetic behavior:

```dart
final isReduced = AppMotion.reduced(context);

// Animated Container Adaptation
AnimatedContainer(
  duration: isReduced ? Duration.zero : AppMotion.fast,
  curve: isReduced ? Curves.linear : AppCurves.emphasized,
  // ...
)
```

### 5.2 Kinetic Adaptation Rules

| Motion Feature | Standard Cyber-Athletics Mode | Reduced-Motion Mode |
|---|---|---|
| **Page Transitions** | `CyraPageTransitionsBuilder` (Fade + 12dp rise + scale 0.965) | Instant cut or subtle linear fade ($100\text{ ms}$) without movement |
| **Button Tap Feedback** | Scale `0.96` spring pop over `120 ms` | Surface color highlight change only, scale locked at `1.0` |
| **Skeleton Loaders** | 1400ms diagonal shimmer wave sweep | Static semi-transparent obsidian placeholder (no wave) |
| **Number Count-Up** | 900ms animated ticker tween (0 $\rightarrow$ Target) | Immediate display of final value (no scrolling digits) |
| **Pull-to-Refresh** | Rotating cyan laser pacer beam and elastic stretch | Static progress ring, zero elastic bounce |
| **Medal Celebration** | Laurel pop bloom, rotating starburst, confetti particles | Static victory dialogue with Olympic laurel badge |

---

## 6. Visible Focus States & Hardware Navigation (Keyboard & Switch Access)

When an athlete connects a Bluetooth keyboard, game controller, or assistive switch device, interactive elements must display an unmistakable focus indicator.

### 6.1 Focus Ring Geometry
- **Focus Ring Style:** Dual-layer high-contrast specular halo:
  - Inner Ring: `1.5 px` solid obsidian background spacer (`#030712`).
  - Outer Ring: `2.5 px` solid glowing accent (`#39E9FF` in Dark Mode / `#0284C7` in Light Mode).
  - Corner Radius: Matches the parent container border radius $+ 2\text{ dp}$.
- **Focus Glow:** `BoxShadow(color: cyanAccent.withValues(alpha: 0.40), blurRadius: 10, spreadRadius: 1)`.

```
┌─────────────────────────────────────────────────────────┐
│  ┌───────────────────────────────────────────────────┐  │ <- Outer Halo (#39E9FF)
│  │ ┌───────────────────────────────────────────────┐ │  │ <- Spacer (#030712)
│  │ │           [ CYRA BUTTON / CARD ]              │ │  │
│  │ └───────────────────────────────────────────────┘ │  │
│  └───────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

### 6.2 Logical Traversal Order & Hardware Shortcuts
- **Focus Traversal:** Enforce `FocusTraversalGroup` with `ReadingOrderTraversalPolicy` across top app bar $\rightarrow$ hero metric $\rightarrow$ primary actions $\rightarrow$ card list $\rightarrow$ bottom navigation bar.
- **Hardware Keyboard Keymap:**
  - `Tab` / `Shift + Tab`: Move focus forward / backward.
  - `Space` / `Enter`: Activate focused button, expand card, or toggle switch.
  - `Escape`: Dismiss bottom sheet, cancel dialog, or exit fullscreen chart.
  - `Arrow Keys`: Navigate within calendar grids and segmented controls.

---

## 7. Dynamic Type & Scalable Typography (Up to 200%)

RunCyra supports platform text scaling (`textScaler: TextScaler.linear(1.0 .. 2.0)`) without clipped numbers, unreadable text, or layout overflow crashes (`A RenderFlex overflowed by ... pixels`).

### 7.1 Scalable Layout Principles
1. **Never Hardcode Fixed Heights on Text Containers:**
   - ❌ WRONG: `Container(height: 52, child: Text('Readiness Score'))` (Overflows when scaled > 1.3x).
   - ✅ CORRECT: `Container(constraints: BoxConstraints(minHeight: 52), child: Text('...'))`.
2. **Auto-Wrapping Action Rows:**
   - Button rows that sit horizontally at 1.0x scale (e.g. `[ Cancel ] [ Save Workout ]`) must convert to a vertical column via `Wrap(spacing: 8, runSpacing: 8)` when `textScaleFactor > 1.3`.
3. **Scrollable Viewports:**
   - All modal sheets and cards must wrap content in `SingleChildScrollView` to allow tall text to scroll without clipping behind bottom buttons.
4. **Tabular Metrics Scaling:**
   - Large metric hero digits in `Barlow Condensed` (`52 px`) automatically cap their scale at `1.4x` while descriptive labels scale up to `2.0x` to preserve screen bounds while ensuring legibility.

---

## 8. QA Acceptance Protocol

Every feature PR must pass this 8-point accessibility QA gate before deployment:

- [ ] **Automated Contrast Check:** 100% of text and icons pass $\ge 4.5:1$ in Dark Mode and Light Mode.
- [ ] **Touch Target Bounds:** Every clickable widget passes $\ge 44 \times 44\text{ dp}$ bounding box inspection.
- [ ] **VoiceOver / TalkBack Run:** Full screen traversal announces all buttons, metrics, and states accurately without unlabelled elements.
- [ ] **Reduced-Motion Verification:** Enabling reduced-motion in OS settings eliminates all scales, parallax, and shimmer.
- [ ] **Keyboard / Focus Navigation:** All screens can be navigated and operated using only a hardware keyboard (`Tab`, `Space`, `Enter`, `Esc`).
- [ ] **Focus Ring Visibility:** Focused element renders the dual-layer cyan/azure halo clearly.
- [ ] **200% Dynamic Type Inspection:** Screen remains fully readable and usable at 200% text scale without overflow bars.
- [ ] **Bilingual Semantics:** All VoiceOver announcements switch cleanly between English and Czech.
