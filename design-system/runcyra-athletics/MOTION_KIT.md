# RunCyra Athletics – Motion & Micro-Interactions Kit
## Motion Philosophy, Easing Tokens, Transition Suite, Haptic Pairing & 36-Screen Prescription

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `design-system/runcyra-athletics/MASTER.md` & `tokens.json`  
> **Code Implementation Reference:** [`../../lib/theme/app_motion.dart`](../../lib/theme/app_motion.dart) & [`../../lib/theme/app_page_transitions.dart`](../../lib/theme/app_page_transitions.dart)  
> **Target Audience:** Flutter Frontend Engineers, Motion Designers, QA Specialists  
> **Accessibility Mandate:** Strict compliance with `MediaQuery.maybeDisableAnimationsOf(context)` and WCAG 2.1 SC 2.3.3.

---

## 1. Executive Summary & Motion Philosophy

In elite athletics, movement is defined by **explosive acceleration, biomechanical precision, and deterministic deceleration**. The **Cyber-Athletics Luxury Motion Language** mirrors this athletic discipline across the digital interface:

- **Zero Cartoon Physics:** No sluggish rubber-band elasticity or juvenile bouncy overshoots. Every motion feels like carbon-fiber spikes anchoring into a stadium track—sharp, confident, and grounded.
- **Micro-Interactions are Tactile & Sensory:** Visual motion is never detached from touch. Button scales, drawer snaps, and pull-to-refresh releases are synchronized with exact physical haptic impulses (< 8ms latency).
- **Tabular Metric Stability:** Split times, heart rate digits, and pace counters animate using mathematical ease-out curves and tabular monospace numerals in `Barlow Condensed`, eliminating horizontal character jitter.
- **Universal Accessibility (`Reduced-Motion`):** Athletes with vestibular conditions or battery-saver profiles experience instant, zero-duration state changes without layout penalties.

---

## 2. Motion Token Architecture

All animations across RunCyra must strictly reference the centralized tokens defined in `AppMotion` (`lib/theme/app_motion.dart`). Hardcoding ad-hoc `Duration` or `Curves` in UI widgets is strictly forbidden.

### 2.1 Easing Curves (`AppMotion.curves`)

```
Curve Token         Flutter Equivalent         Cubic-Bezier Formula               Visual Behavior & Purpose
─────────────────────────────────────────────────────────────────────────────────────────────────────────────
standard            Curves.easeOutCubic        cubic-bezier(0.215, 0.61, 0.355, 1)  Snappy entry, gentle glide. Used for taps, toggles, chips.
emphasized          Curves.easeOutQuint        cubic-bezier(0.23, 1.0, 0.32, 1.0)   High-speed burst, elongated settle. Used for counters & cards.
springy             Curves.easeOutBack         cubic-bezier(0.175, 0.885, 0.32, 1.2)Taut mechanical snap. Used for badges, trophies, checkmarks.
decelerate          Curves.decelerate          cubic-bezier(0.0, 0.0, 0.2, 1.0)     Decelerating momentum. Used for drawer & sheet flings.
linearSweep         Curves.linear              cubic-bezier(0.0, 0.0, 1.0, 1.0)     Continuous loop. Used for radar sweep & skeleton shimmer.
```

---

### 2.2 Duration Scale Tokens (`AppMotion.durations`)

```
Token               Duration    Typical Interactive Use Cases
─────────────────────────────────────────────────────────────────────────────────────────────────────────────
AppMotion.micro     120 ms      Button tap press-down, checkbox tick, chip selection, switch flip.
AppMotion.fast      220 ms      Button release spring, tooltip fade, dropdown reveal, banner alert slide.
AppMotion.medium    400 ms      Modal bottom sheet glide, card expansion, filter drawer reveal.
AppMotion.slow      600 ms      Page-level navigation, 3D stadium canvas transitions, radar sector sweep.
AppMotion.count     900 ms      Number ticker count-up (splits, distance, pace), gauge ring fills.
AppMotion.stagger    55 ms      Per-item delay in staggered list and grid entrances (max 6 items = 330ms).
AppMotion.shimmer  1400 ms      Continuous shimmer sweep cycle period for CyraSkeleton.
```

---

## 3. Screen Transitions Suite

RunCyra enforces a unified, platform-agnostic transition language (`CyraPageTransitionsBuilder` in `lib/theme/app_page_transitions.dart`):

### 3.1 Standard Page Push Transition (`CyraPageTransitionsBuilder`)
- **Incoming Screen:**
  - Opacity: `0.0` -> `1.0` over `600ms` via `AppMotion.emphasized`.
  - Vertical Translation: Slides up from `Offset(0, 0.03)` (approx. 24dp) to `Offset.zero`.
  - Subtle Scale: Settles from `0.985` to `1.0`.
- **Outgoing Screen:**
  - Opacity: Fades slightly from `1.0` to `0.92` over `600ms`.
  - Receding Parallax: Retracts upward by `Offset(0, -0.015)`.

### 3.2 Modal Bottom Sheet Presentation (`CyraModal`)
- **Entrance:** Vertical slide from `Offset(0, 1.0)` to `Offset.zero` over `400ms` via `AppMotion.medium` (`easeOutCubic`).
- **Frosted Backdrop Scrim:** Gaussian blur animates from `0px` to `18px` while black tint fades from `0.0` to `0.65`.
- **Dismissal:** Accelerating downward slide over `220ms` via `Curves.easeInCubic`.

### 3.3 Lateral Tab Navigation
- **Swipe / Tab Switch:** Horizontal cross-fade over `250ms` with a subtle 20dp lateral parallax shift. No jarring blank frames.

---

## 4. Micro-Interactions Deep Dive

### 4.1 Tactile Button Press-Down (`CyraButton`)

Every interactive button must implement physical compression feedback:

```
[ UNPRESSED ]                 [ TOUCH DOWN (120ms) ]               [ RELEASE / TRIGGER (180ms) ]
Scale: 1.0                    Scale: 0.96 (Cards: 0.97)            Scale: 1.0
Border: rgba(255,255,255,0.08)Border: rgba(57,233,255,0.30)        Border: rgba(255,255,255,0.08)
Glow: 0px                     Glow: +8px Laser Cyan                Haptic: mediumImpact()
```

```dart
// Micro-interaction implementation recipe:
GestureDetector(
  onTapDown: (_) {
    setState(() => _isPressed = true);
    HapticFeedback.selectionClick();
  },
  onTapUp: (_) => setState(() => _isPressed = false),
  onTapCancel: () => setState(() => _isPressed = false),
  child: AnimatedScale(
    scale: _isPressed ? 0.96 : 1.0,
    duration: AppMotion.micro,
    curve: AppMotion.standard,
    child: AnimatedContainer(
      duration: AppMotion.micro,
      decoration: BoxDecoration(
        border: Border.all(
          color: _isPressed 
            ? AppTheme.accentTraining.withValues(alpha: 0.3) 
            : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: widget.child,
    ),
  ),
)
```

---

### 4.2 Pull-to-Refresh HUD (`CyraPullToRefresh`)
- **Pull Distance:** Resistance curves apply after 48dp; activation threshold is reached at **72 dp**.
- **Visual Feedback:** A laser-cyan stadium pacer strip expands outward from screen top with an ambient radial floodlight glow.
- **Haptic Trigger:** An unmistakable `HapticFeedback.mediumImpact()` fires at the exact moment the 72dp threshold is breached.
- **Active Refresh:** Continuous 360° rotation loop of the cyan track pacer ring at `900ms` per revolution until telemetry sync completes.

---

### 4.3 Skeleton Shimmer Sweep (`CyraSkeleton`)
- **Base Color:** Deep Slate `rgba(255, 255, 255, 0.06)` against obsidian card bases.
- **Highlight Color:** Specular white `rgba(255, 255, 255, 0.16)`.
- **Sweep Angle:** 20° diagonal gradient sweep across widgets.
- **Period:** Strict `1400ms` loop.
- **Content Transition:** When real network data arrives, the skeleton cross-fades into content over `220ms` (`AppMotion.fast`) with zero layout jump.

---

### 4.4 Success States & Record Celebrations
1. **Checkmark Draw Animation:** SVG path-length draw from 0% to 100% over `300ms` with `HapticFeedback.lightImpact()`.
2. **Personal Best / Gold Medal Bloom:**
   - Laurel wreath scales from `0.7` to `1.05` over `400ms` via `AppMotion.springy`, settling to `1.0`.
   - Ambient gold radial drop glow flashes from `0.0` to `0.5` opacity.
   - Haptic trigger: Dual `HapticFeedback.heavyImpact()` pulse (60ms apart).
3. **Particle Confetti:** Holographic polygon sparks burst outward in 360° vectors over `800ms`.

---

### 4.5 Number Count-Up Ticker (`CyraNumberTicker`)
Split times, pace values, and recovery percentages must never snap abruptly from 0 to final value:
- **Duration:** Exactly `900ms` (`AppMotion.count`).
- **Curve:** `AppMotion.emphasized` (`Curves.easeOutQuint`).
- **Typography:** Rendered strictly in `Barlow Condensed` with `FontFeature.tabularFigures()` enabled to guarantee digit column stability.

---

## 5. Reduced-Motion Architecture (`AppMotion.reduced`)

To protect users with vestibular motion sensitivities and adhere to **WCAG 2.1 SC 2.3.3**:

### 5.1 Global Guard Pattern
```dart
// Check reduced motion anywhere in the widget tree:
if (AppMotion.reduced(context)) {
  // Skip transition animations, display final static state instantly
  return finalContent;
}

// Clamp duration dynamically:
final effectiveDuration = AppMotion.adapt(context, AppMotion.medium);
```

### 5.2 Behavior Adjustments Under Reduced-Motion:
- **Page Transitions:** Immediate cut (0ms) without spatial slides or scaling.
- **Skeletons:** Static, low-opacity placeholders without the 1400ms shimmer sweep.
- **Number Counters:** Directly displays final numeric string (e.g. `00:09.58`) without ticker counting.
- **Button Press:** Opacity dims from `1.0` to `0.85` without geometric scale down.
- **Gyroscopic 3D Tilt:** Parallax tilt in stadium and card HUD is permanently locked at zero degrees.

---

## 6. Physical Haptic Pairing Matrix

Visual motion without tactile confirmation creates a hollow user experience. The table below specifies the mandatory pairing between UI visual events and device haptics:

| Visual Interaction Event | Visual Token / Curve | Mandatory Haptic Method | System Impact / Feel |
|---|---|---|---|
| **Tab Switch / Navigation** | 250ms cross-fade | `HapticFeedback.selectionClick()` | Light, crisp tactile tick |
| **Button Press-Down** | Scale 0.96 over 120ms | `HapticFeedback.selectionClick()` | Immediate mechanical click |
| **Filter Chip Select** | Cyan border glow | `HapticFeedback.selectionClick()` | Micro-tick |
| **Pull-to-Refresh Lock** | Pacer beam threshold | `HapticFeedback.mediumImpact()` | Solid latch feeling |
| **Form Error Shake** | 3-cycle horizontal shake | `HapticFeedback.heavyImpact()` | Distinct warning vibration |
| **Personal Best Unlocked** | Gold medal wreath bloom | `HapticFeedback.heavyImpact()` (x2) | Triumphant double thud |
| **Sector Turf Captured** | Hexagon radar pulse | `HapticFeedback.mediumImpact()` | Confirmatory pulse |
| **BLE Sensor Paired** | Heart rate pulse sync | `HapticFeedback.lightImpact()` | Rhythmic heartbeat tap |
| **Slit-Scan Replay Scrubber**| Frame-by-frame drag | `HapticFeedback.selectionClick()` | Rotary dial tick per frame |

---

## 7. Comprehensive 36-Screen Motion Prescription

This prescription operationalizes motion across all **36 screens** audited in `docs/DESIGN_IMPLEMENTATION_AUDIT.md`:

### 7.1 Priority P0: Critical Core User Funnel (7 Screens)

| Screen File | Core Motion Prescription | Duration Token | Haptic Pairing | Reduced-Motion Fallback |
|---|---|---|---|---|
| `lib/screens/today_screen.dart` | Staggered entrance for readiness ring, metric grid, and coach card; count-up ticker on readiness score. | `stagger` (55ms), `count` (900ms) | `selectionClick()` on card tap | Instant render of all cards; static score without count-up. |
| `lib/screens/setup/welcome_onboarding_screen.dart` | 4-step carousel slide transition with page dot morph; final slide gold pulse. | `slow` (600ms), `micro` (120ms) | `selectionClick()` on Next/Skip | Direct instant jump between slides without slide translation. |
| `lib/screens/training/training_session_detail_screen.dart` | Slit-scan video scrubbing spring; lap split table stagger entrance; elevation graph bezier draw. | `medium` (400ms), `stagger` (55ms) | `selectionClick()` on scrub tick | Static elevation graph; immediate split table render. |
| `lib/screens/wellness/gym_anatomy/gym_anatomy_screen.dart` | 3D muscle mesh rotation glide; muscle group tap zoom-in and fatigue aura pulse. | `slow` (600ms), `fast` (220ms) | `mediumImpact()` on muscle select | Instant camera jump to selected muscle group without zoom. |
| `lib/screens/map/map_screen.dart` | Radar sweep cone loop; claimed hex sector scale-in with glowing border beacon. | `linearSweep` (1400ms), `springy` | `mediumImpact()` on sector claim | Static sector polygons without radar sweep rotation. |
| `lib/screens/social/social_screen.dart` | Feed card pull-to-refresh; like button spring bounce (scale 1.2 -> 1.0); modal comments slide. | `springy` (220ms), `medium` (400ms) | `lightImpact()` on like/duel | Instant comment sheet; immediate like state change. |
| `lib/screens/profile/settings_screen.dart` | Language selection radio checkmark draw; vault lock toggle switch with spring slide. | `micro` (120ms), `fast` (220ms) | `selectionClick()` on switch toggle | Instant toggle state change. |

---

### 7.2 Priority P1: Major Hubs & Workflows (15 Screens)

| Screen File | Motion Implementation Rule | Duration Token | Haptic Binding |
|---|---|---|---|
| `lib/screens/activity_screen.dart` | Activity list tile stagger; filter tab lateral slide. | `stagger` (55ms), `fast` (220ms) | `selectionClick()` |
| `lib/screens/training_screen.dart` | Workout category carousel expand; quick-start CTA scale down. | `micro` (120ms), `medium` (400ms) | `mediumImpact()` on start |
| `lib/screens/command_deck/command_deck_screen.dart` | Telemetry gauge dial tweens; active stadium mode HUD reveal. | `count` (900ms), `slow` (600ms) | `selectionClick()` |
| `lib/screens/wellness/wellness_screen.dart` | HRV recovery wave bezier draw; sleep stage breakdown expansion. | `medium` (400ms), `count` (900ms) | `selectionClick()` |
| `lib/screens/nutrition/nutrition_screen.dart` | Macro nutrient ring progress sweep; meal tile dismissal slide. | `count` (900ms), `fast` (220ms) | `lightImpact()` |
| `lib/screens/game_mode/game_mode_screen.dart` | Unity stadium camera dolly; athlete RPG attribute progress fill. | `slow` (600ms), `count` (900ms) | `mediumImpact()` |
| `lib/screens/social/feed_screen.dart` | Pull-to-refresh pacer beam; story avatar ring pulse glow. | `fast` (220ms), `medium` (400ms) | `selectionClick()` |
| `lib/screens/social/leaderboard_screen.dart` | Stepped podium block vertical rise (1st, 2nd, 3rd staggered). | `stagger` (80ms), `springy` | `heavyImpact()` on 1st place |
| `lib/screens/profile/personal_bests_screen.dart` | Gold trophy medal laurel bloom on new PB entries; count-up times. | `springy` (400ms), `count` (900ms) | `heavyImpact()` |
| `lib/screens/today/today_analytics_screen.dart` | Day-over-day readiness trend line draw; split comparison stagger. | `count` (900ms), `stagger` (55ms) | `selectionClick()` |
| `lib/screens/security/audit_logs_screen.dart` | Cryptographic hash verified checkmark draw; log item stagger. | `fast` (220ms), `stagger` (35ms) | `selectionClick()` |
| `lib/screens/training/interval_builder_screen.dart`| Interval block drag-and-drop reorder with scale 1.04 lift. | `micro` (120ms), `fast` (220ms) | `mediumImpact()` on drag |
| `lib/screens/training/gps_tracking_screen.dart` | Live pace ticker count-up; km split milestone HUD banner slide. | `count` (900ms), `fast` (220ms) | `heavyImpact()` per completed km |
| `lib/screens/training/live_workout_screen.dart` | Live heart rate zone ring pulse at current BPM frequency. | dynamic BPM period | `lightImpact()` on zone change |
| `lib/screens/setup/discipline_selection_screen.dart`| Discipline card scale 1.05 expansion on active select. | `fast` (220ms), `springy` | `selectionClick()` |

---

### 7.3 Priority P2: Utility & Specialized Screens (14 Screens)

| Screen File | Motion Implementation Rule | Duration Token | Haptic Binding |
|---|---|---|---|
| `lib/screens/setup/account_setup_screen.dart` | Step transition fade-slide; input validation checkmark draw. | `fast` (220ms) | `selectionClick()` |
| `lib/screens/setup/health_permission_screen.dart` | Permission toggle switch; biometric shield pulse on allow. | `micro` (120ms) | `mediumImpact()` |
| `lib/screens/setup/cloud_sync_screen.dart` | Cloud-to-local sync arrows rotation loop; success checkmark. | `linearSweep`, `springy` | `mediumImpact()` |
| `lib/screens/news/news_feed_screen.dart` | Article card parallax image header; stagger list entrance. | `stagger` (55ms) | `selectionClick()` |
| `lib/screens/news/news_article_screen.dart` | Hero image collapse on scroll into compact app bar. | `fast` (220ms) | None |
| `lib/screens/nutrition/recipe_detail_screen.dart` | Ingredient checklist strikethrough animation; macro bar fill. | `fast` (220ms) | `selectionClick()` |
| `lib/screens/security/vault_security_screen.dart` | Biometric fingerprint scan ring sweep; lock icon spring release. | `medium` (400ms), `springy` | `heavyImpact()` on unlock |
| `lib/screens/security/backup_restore_screen.dart` | Restore progress bar fill with glowing leading dot. | `count` (900ms) | `mediumImpact()` on complete |
| `lib/screens/profile/edit_profile_screen.dart` | Avatar photo crop modal slide-up; save CTA button press. | `medium` (400ms), `micro` | `selectionClick()` |
| `lib/screens/profile/gear_locker_screen.dart` | Shoe milage gauge fill; retirement badge flip. | `count` (900ms), `springy` | `selectionClick()` |
| `lib/screens/profile/badge_collection_screen.dart`| Badge tap modal pop-out with 3D gyroscopic shine. | `springy` (350ms) | `mediumImpact()` |
| `lib/screens/social/club_detail_screen.dart` | Join club CTA transformation to joined checkmark pill. | `fast` (220ms) | `mediumImpact()` |
| `lib/screens/social/direct_message_screen.dart` | Message bubble slide-in from bottom; send button spring tap. | `fast` (180ms), `micro` | `lightImpact()` on send |
| `lib/screens/map/route_preview_screen.dart` | GPX route line trace from start to finish over 800ms. | `slow` (800ms) | `selectionClick()` |

---

## 8. QA Verification Checklist

Before motion code is approved for release:

- [ ] **Token Adherence:** Static analysis confirms zero hardcoded `Duration(milliseconds: ...)` outside of `AppMotion`.
- [ ] **Tabular Numerals:** All split timers and counters use `Barlow Condensed` with tabular figures (no width jitter).
- [ ] **Touch Target Scale:** Every interactive button visibly compresses to `0.96` (or `0.97`) on tap down with haptic feedback.
- [ ] **Pull-to-Refresh Haptic:** Physical haptic click fires at exactly 72dp pull distance.
- [ ] **Reduced-Motion Verification:** Enabling "Reduce Motion" in iOS / Android Settings immediately stops all animations and transitions.
- [ ] **60/120 FPS Frame Budget:** Micro-interactions execute with zero jank or dropped frames on standard mobile hardware.
