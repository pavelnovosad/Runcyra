---
stitch-project-id: 800580698834251629
stitch-workspace-id: 716b6049-c794-470b-9d3d-3f75ea5f3627
repository: pavelnovosad/Runcyra
---
# Project Vision & Constitution — RunCyra Athletics

> **AGENT INSTRUCTION:** Read this file before every `stitch-loop` iteration. It serves as the project's "Long-Term Memory." Always cross-check `design-system/runcyra-athletics/MASTER.md` and `.stitch/DESIGN.md`.

## 1. Core Identity
* **Project Name:** RunCyra Athletics
* **Stitch Project ID:** `800580698834251629`
* **GitHub Repository:** `https://github.com/pavelnovosad/Runcyra`
* **Mission:** An Olympic-grade athletics training, GPS route conquest, sports nutrition, recovery wellness, and 3D career progression ecosystem.
* **Target Audience:** Track & field athletes, competitive runners, coaches, and data-driven endurance athletes.
* **Voice:** Authoritative, kinetic, Olympic-precision, encouraging, and zero-fluff.

## 2. Visual Language (Stitch Prompt Strategy)
*Strictly adhere to these descriptive rules when prompting Stitch. Source of truth: `.stitch/DESIGN.md` and `lib/theme/app_theme.dart`.*

* **The "Vibe" (Adjectives):**
    * *Primary:* **Clean Apple HIG** (iOS Grouped Light Surface `#F2F2F7`, pure crisp `#FFFFFF` Bento cards, maximum outdoor daylight legibility).
    * *Secondary:* **Tactile Precision** (Hairline `1px` `rgba(0, 0, 0, 0.08)` borders, subtle soft shadows `rgba(0, 0, 0, 0.04)`, zero sci-fi glow clutter).
    * *Tertiary:* **Kinetic Tabular Clarity** (`SF Pro` / `Outfit` UI typography with `FontFeature.tabularFigures()` metrics for splits, pace, and leaderboards).
* **Color Philosophy (Semantic):**
    * **Canvas:** iOS `systemGroupedBackground` (`#F2F2F7`), Card Surface (`#FFFFFF`), Elevated (`#E5E5EA`), Hairline (`rgba(0, 0, 0, 0.08)`).
    * **Text:** Primary Label (`#1C1C1E`), Secondary Label (`#6C6C70`), Tertiary Label (`#8E8E93`).
    * **Primary Athletic Action / Track:** Track Orange (`#FF5E3A`).
    * **Navigation / Interactive / Focus:** Apple System Blue (`#007AFF`).
    * **Wellness / Connected Sensors:** Apple Accessible Green (`#248A3D`).
    * **Streaks / Caution:** Apple Accessible Amber (`#D97706`).
    * **Cardio / Heart Rate / Duels:** Apple Cardio Pink (`#FF2D55`).
* **Explicit Prohibitions:**
    * Never use `AppCinematicBackground`, `HolographicShine`, `GlowEffect`, `HoloWireframeSkeleton`, or dark obsidian sci-fi canvases.

## 3. Architecture & File Structure
* **Stitch Staging Area:** `.stitch/designs/{page}.html` and `.stitch/designs/{page}.png` (generate both `390px` mobile and `1280px` desktop responsive prototypes)
* **Integrated Web Preview Output:** `site/public/{page}.html` (for local `stitch-loop` HTML/CSS validation and visual preview before porting components to Flutter `lib/screens/` or `design-system/`)
* **Flutter Production Source:** `lib/screens/`, `lib/widgets/`, `design-system/runcyra-athletics/`
* **Navigation Strategy:** Persistent 4-tab bottom navigation dock (`Today`, `Training`, `Nutrition`, `Profile` — plus `Game` only in `AthleteAppMode.experimental`) with contextual quick-actions and cross-links across generated HTML previews.

## 4. Live Sitemap (Current State)
*The Agent MUST update this section when a new page is successfully generated and integrated (covering both `390px` mobile and `1280px` desktop viewports).*

* [x] `today.html` - Today Command Dashboard (readiness score, streaks, AI coach actions, daily workout preview).
* [x] `training.html` - Training Log & Adaptive Plan (weekly calendar, Z1–Z5 zone breakdown, splits & pace/HR graphs).
* [x] `map.html` - GPS Route Conquest & Area Map (route polyline overlay, closed-loop territory capture, splits).
* [x] `nutrition.html` - Today's Meal & Macro Telemetry (macro rings, hydration, Mifflin-St Jeor target, barcode scan CTA).
* [x] `personal-bests.html` - Personal Bests & WA Progression Hub (Debut to World Class level ladder, PR cards, story share).
* [x] `wellness.html` - Wellness, HRV & Recovery Atlas (readiness, fatigue vs acute/chronic load, muscle recovery).
* [x] `rankings.html` - Rankings, 3D Career Vista & Social Clubs (leaderboards, club roster, cooperative relay challenges).
* [ ] `settings.html` - Profile, Appearance, Help & Support & Integrations (Strava OAuth, AWS Cloud Backup).

## 5. The Roadmap (Backlog)
*If `.stitch/next-prompt.md` is empty or completed, pick the next highest-priority item from here.*

### High Priority
- [x] **Today Dashboard (`today`):** Flagship command deck combining readiness ring, streak tiles, AI coach prompt, and today's planned track session.
- [x] **Training Log & Plan (`training`):** Weekly adaptive microcycle view with Z1–Z5 intensity distribution bar and pace/HR chart.
- [x] **Nutrition & Macro Hub (`nutrition`):** Macro rings, hydration progress, and meal cards using Apple Accessible Green (`#248A3D`) on Clean Apple HIG light cards.
- [x] **Personal Bests Hub (`personal-bests`):** Accessible Amber (`#D97706`) World Athletics score ladder and PR trophy showcase.

### Medium Priority
- [ ] **GPS Map Conquest (`map`):** Light daylight Apple Maps styling (`390px` mobile & `1280px` desktop) with Track Orange (`#FF5E3A`) and System Blue (`#007AFF`) route polylines and territory stats.
- [x] **Wellness & Recovery (`wellness`):** Accessible Green (`#248A3D`) / Cardio Pink (`#FF2D55`) HRV trend, sleep readiness, and muscle recovery status.
- [x] **Rankings & Social Clubs (`rankings`):** Cardio Pink (`#FF2D55`) / Track Orange (`#FF5E3A`) relay duels, club feed, and 3D stadium progression card.
- [ ] **Profile & Settings (`settings`):** Clean Apple HIG settings list (`390px` mobile & `1280px` desktop) with Strava OAuth sync status, AWS Cloud Backup, Help & Support (`mailto:support@runcyra.com`), and privacy controls.

## 6. Creative Freedom Guidelines
*When the backlog is empty, follow these guidelines to innovate.*

1. **Stay On-Brand:** Strictly maintain Clean Apple HIG (`#F2F2F7` canvas, `#FFFFFF` cards, `#1C1C1E` primary ink, `tabular-nums` figures, WCAG AA contrast, zero dark obsidian or sci-fi glow clutter).
2. **Enhance the Core:** Every new screen must support `390px` mobile and `1280px` desktop viewports and tie directly into RunCyra's training, nutrition, recovery, GPS, or athletics career ecosystem.
3. **Naming Convention:** Use lowercase kebab-case filenames (e.g., `race-day-prep.html`).

### Ideas to Explore
*Pick one, build it, then REMOVE it from this list.*

- [ ] `workout-detail.html` - Deep-dive session split inspector with Z1–Z5 donut and telemetry curve
- [ ] `onboarding.html` - Clean Apple HIG onboarding flow with `startingWeeklyKm` calibration and permission prompts
- [ ] `year-in-review.html` - Apex Ledger 9:16 wrapped summary card with PR laurels and streak heatmap
- [ ] `coach-chat.html` - AI Coach diagnostic studio and auto-replan confirmation modal

## 7. Rules of Engagement
1. Do not recreate pages already marked `[x]` in Section 4 (except when adding missing `1280px` desktop responsive variants).
2. Always include the Section 2 & 3 Clean Apple HIG block from `.stitch/DESIGN.md` in `.stitch/next-prompt.md`.
3. Always update `.stitch/next-prompt.md` and `.stitch/metadata.json` before completing an iteration.
4. Keep navigation links consistent (`today.html`, `training.html`, `nutrition.html`, `settings.html`, with contextual links to `map.html`, `wellness.html`, `rankings.html`) with zero `href="#"` dead links.
