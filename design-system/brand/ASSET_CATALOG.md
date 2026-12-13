# RunCyra Athletics – Vector Asset Catalog & QA Checklist

> **Standard:** Cyber-Athletics Luxury  
> **Source of Truth:** `design-system/runcyra-athletics/tokens.json` & `MASTER.md`  
> **Version:** 3.0.0  
> **Target Platform:** Flutter (iOS / Android / macOS / Web) & Web Showcase

---

## 1. Executive Summary

This catalog documents the entire vector SVG brand asset library for **RunCyra Athletics**. All assets are engineered to conform strictly to the **Cyber-Athletics Luxury** design language: deep obsidian canvas backgrounds (`#030712`, `#070B19`), 1px specular highlight rims (`rgba(255, 255, 255, 0.08)`), high-visibility kinetic accent glows (Laser Cyan `#39E9FF`, Radiant Orange `#FB923C`, Emerald Mint `#34D399`, Electric Magenta `#FF31E3`, Olympic Gold `#F59E0B`), and precision athletic geometry.

The entire asset library is stored in two synchronized locations:
1. Master Design System: `design-system/runcyra-athletics/brand/`
2. Root Mirror: `design-system/brand/`

---

## 2. Directory Structure

```
design-system/runcyra-athletics/brand/
├── BRAND_GUIDELINES.md             # Core brand philosophy & clearspace rules
├── ASSET_CATALOG.md                # This comprehensive catalog & QA specification
├── logos/                          # 9 official logo & mark editions
│   ├── runcyra_app_icon.svg        # 1024x1024 Master iOS/Android Squircle Icon
│   ├── runcyra_logo_monogram.svg   # 512x512 Master Obsidian Tile Monogram
│   ├── runcyra_logo_wordmark.svg   # 900x240 Master Obsidian Banner Wordmark
│   ├── runcyra_logo_light.svg      # 900x240 Light Mode / Print Edition Wordmark
│   ├── runcyra_monogram_light.svg  # 512x512 Light Canvas Monogram
│   ├── runcyra_monogram_transparent.svg # 512x512 Transparent Background Monogram
│   ├── runcyra_monogram_monochrome.svg  # 512x512 Slate/White Single-Color Mark
│   ├── runcyra_wordmark_transparent.svg # 900x240 Transparent Wordmark for Overlays
│   └── runcyra_wordmark_monochrome.svg  # 900x240 Monochrome Slate Wordmark
├── illustrations/                  # Mobile visuals & responsive state suites
│   ├── splash_brand_artwork.svg    # 1080x1920 Full-bleed Mobile Splash Art
│   ├── onboarding_hero.svg         # 800x600 3D Stadium & Biomechanics Hero
│   ├── onboarding/                 # 320x240 Onboarding 4-Step Carousel Vector Suite (< 4 KB)
│   │   ├── onboarding_step1_arena.svg     # Olympic Arena & 26 Disciplines (3.59 KB)
│   │   ├── onboarding_step2_telemetry.svg # Biomechanical HUD & 1/1000s Splits (3.94 KB)
│   │   ├── onboarding_step3_conquest.svg  # 3D Radar Turf & Club Relays (3.63 KB)
│   │   └── onboarding_step4_privacy.svg   # 100% Offline Vault & Biometric Shield (3.99 KB)
│   └── states/                     # 360x260 Empty & Error State Illustrations Suite
│       ├── empty_today_schedule.svg     # Rejuvenation pod & vital recovery pulse
│       ├── empty_training_log.svg       # Starting blocks & track speed chevron
│       ├── empty_map_conquest.svg       # 3D radar topography & unclaimed sectors
│       ├── empty_stats_analytics.svg    # Clean baseline oscilloscope & reticle
│       ├── empty_social_leaderboard.svg # Olympic podium blocks & search scan
│       ├── error_network_offline.svg    # Disconnected dish & local vault shield
│       ├── error_gps_signal.svg         # Satellite loss beam & caution geo-reticle
│       ├── error_hardware_sensor.svg    # BLE chest strap pod & broken ECG wave
│       └── error_generic_failure.svg    # Fractured core shield & retry arrows
├── launch/                         # Store Launch Kit vector blueprints
│   ├── feature_graphic_play_store.svg # 1024x500 Google Play Feature Graphic
│   ├── store_card_01_stadium_3d.svg   # 1242x2688 3D Olympic Stadium
│   ├── store_card_02_training_log.svg # 1242x2688 Training Log & Precision GPS
│   ├── store_card_03_biomechanics.svg # 1242x2688 Real-Time Biomechanics & HUD
│   ├── store_card_04_nutrition.svg    # 1242x2688 Metabolic Nutrition & Fueling
│   ├── store_card_05_muscle_atlas.svg # 1242x2688 Muscle Load & Cryotherapy
│   ├── store_card_06_territory_conquest.svg # 1242x2688 Territory Conquest
│   ├── store_card_07_world_athletics.svg    # 1242x2688 WA Top Lists & Relays
│   ├── store_card_08_video_referee.svg      # 1242x2688 1/1000s Photo-Finish
│   ├── store_card_09_offline_privacy.svg    # 1242x2688 100% Offline Privacy
│   └── store_card_10_olympic_coach.svg      # 1242x2688 Autonomous Olympic Coach
├── share/                          # Social Media Share Cards (1080x1920 & 1080x1080) (< 8 KB)
│   ├── share_card_photo_finish.svg     # 1080x1920 Stories Photo-Finish Slit-Scan (7.57 KB)
│   ├── share_card_training_summary.svg # 1080x1920 Stories Training Recap HUD (7.87 KB)
│   ├── share_card_personal_best.svg    # 1080x1080 Feed Olympic Gold Laurel PB (6.83 KB)
│   └── share_card_turf_conquest.svg    # 1080x1080 Feed 3D Radar Turf Claimed (7.10 KB)
├── disciplines/                    # 26 Unified Olympic & WA Discipline Icons (64x64)
│   ├── sprint_60m.svg              # 60m Sprint (Indoor)
│   ├── sprint_100m.svg             # 100m Sprint
│   ├── sprint_200m.svg             # 200m Curve Sprint
│   ├── sprint_400m.svg             # 400m Sprint Stagger
│   ├── middle_800m.svg             # 800m Middle Distance
│   ├── middle_1500m.svg            # 1500m Metric Mile
│   ├── middle_3000m.svg            # 3000m Track Distance
│   ├── distance_5000m.svg          # 5000m Track Long Distance
│   ├── distance_10000m.svg         # 10000m Track Endurance
│   ├── half_marathon.svg           # 21.1km Half Marathon Road
│   ├── marathon.svg                # 42.195km Marathon Road
│   ├── hurdles_60m.svg             # 60m Hurdles (Indoor)
│   ├── hurdles_100m.svg            # 100m Hurdles (Women's)
│   ├── hurdles_110m.svg            # 110m High Hurdles (Men's)
│   ├── hurdles_400m.svg            # 400m Intermediate Hurdles
│   ├── steeplechase_3000m.svg      # 3000m Steeplechase & Water Jump
│   ├── long_jump.svg               # Long Jump Runway & Hang Flight
│   ├── triple_jump.svg             # Triple Jump (Hop, Step, Jump)
│   ├── high_jump.svg               # High Jump Fosbury Flop
│   ├── pole_vault.svg              # Pole Vault Flex & Apex Clearance
│   ├── shot_put.svg                # Shot Put Circle & Iron Sphere
│   ├── discus_throw.svg            # Discus Throw Rotational Plate
│   ├── hammer_throw.svg            # Hammer Throw Wire & Orbital Orbit
│   ├── javelin_throw.svg           # Javelin Throw Aerodynamic Spear
│   ├── decathlon_combined.svg      # Decathlon / Combined Events Crown
│   └── relay_4x100m.svg            # 4x100m Relay Baton Handoff
├── icons/                          # Android Adaptive, iOS 18 Tinted & Monochrome App Icons
│   ├── android_adaptive_foreground.svg       # 108x108 dp, 72dp Safe Zone Monogram + Glow
│   ├── android_adaptive_background.svg       # 108x108 dp, Obsidian Radial + Radar Timing Rings
│   ├── android_adaptive_background_light.svg # 108x108 dp, Daylight Porcelain + Slate Rings
│   ├── android_monochrome_icon.svg           # 108x108 dp, Material You Pure Silhouette
│   ├── ios_app_icon_dark.svg                 # 1024x1024 px Master Obsidian Dark Icon
│   ├── ios_app_icon_light.svg                # 1024x1024 px Master Daylight Porcelain Icon
│   └── ios_app_icon_tinted.svg               # 1024x1024 px iOS 18 Tinted Luminance Mask
├── launch-screens/                 # Zero-FOIT Native Splash & Cold Boot Screens
│   ├── launch_screen_android_dark.svg        # 1080x2400 px Android 12+ Splash API Dark
│   ├── launch_screen_android_light.svg       # 1080x2400 px Android 12+ Splash API Light
│   ├── launch_screen_ios_dark.svg            # 1242x2688 px (9:19.5) iPhone Launch Dark
│   └── launch_screen_ios_light.svg           # 1242x2688 px (9:19.5) iPhone Launch Light
├── preview-video/                  # 30s 60 FPS App Store & Google Play Storyboard Keyframes
│   ├── scene1_hook_ignition.svg              # 1080x1920 px (00:00–03.5s) Monogram Reveal & Hook
│   ├── scene2_telemetry_hud.svg              # 1080x1920 px (03.5–08.0s) Dynamic Island & 1/1000s HUD
│   ├── scene3_gps_conquest.svg               # 1080x1920 px (08.0–12.5s) 3D Radar Turf Conquest
│   ├── scene4_stadium_photo_finish.svg       # 1080x1920 px (12.5–17.5s) 3D Stadium & 2000 FPS Gate
│   ├── scene5_personal_best.svg              # 1080x1920 px (17.5–22.0s) Personal Record & Muscle Atlas
│   ├── scene6_social_relay.svg               # 1080x1920 px (22.0–26.5s) 4x100m Relay & 1080x1920 Share
│   └── scene7_sovereign_cta.svg              # 1080x1920 px (26.5–30.0s) Monolithic CTA & Store Badges
└── year-in-review/                 # 1080x1920 Annual Wrapped Story Cards & Apex Ledger
    ├── review_card_01_annual_volume.svg      # 1080x1920 px (Chapter 01) 2,842.6 KM & Vert Output
    ├── review_card_02_personal_bests.svg     # 1080x1920 px (Chapter 02) 14 New PRs & Gold Laurels
    ├── review_card_03_training_streaks.svg   # 1080x1920 px (Chapter 03) 64-Day Streak & 365d Grid
    ├── review_card_04_top_discipline.svg     # 1080x1920 px (Chapter 04) 100m Sprint & WA Points
    ├── review_card_05_territory_conquest.svg # 1080x1920 px (Chapter 05) 38 Sectors & Zátopek Oval
    ├── review_card_06_biometric_readiness.svg# 1080x1920 px (Chapter 06) 88.6% Recovery & 42 BPM HR
    └── review_card_07_apex_persona.svg       # 1080x1920 px (Chapter 07) Supersonic Sovereign & QR
```

---

## 3. Brand Logo Suite

| Asset File | Native Res | Canvas Type | Primary Accent Tokens | Ideal Use Cases |
|---|---|---|---|---|
| `runcyra_app_icon.svg` | 1024 x 1024 | Squircle rx=224 | Laser Cyan (`#39E9FF`), Crimson (`#FF3E55`), Gold (`#FBBF24`) | App Store, Google Play, macOS dock, web favicon |
| `runcyra_logo_monogram.svg` | 512 x 512 | Obsidian rx=112 | Laser Cyan, Neon Crimson, Olympic Gold | In-app loading, profile hero avatar, splash loader |
| `runcyra_logo_wordmark.svg` | 900 x 240 | Obsidian rx=28 | Laser Cyan, Neon Crimson, White (`#F8FAFC`) | Desktop header, pitch presentations, partner decks |
| `runcyra_logo_light.svg` | 900 x 240 | Crisp Slate (`#F8FAFC`) | Electric Cyan (`#0284C7`), Deep Crimson (`#E11D48`) | Light mode UI, PDF export invoices, corporate documents |
| `runcyra_monogram_light.svg` | 512 x 512 | Crisp Slate (`#F8FAFC`) | Electric Cyan, Deep Crimson, Gold (`#D97706`) | Light-mode app icon variant, printable certificates |
| `runcyra_monogram_transparent.svg` | 512 x 512 | Transparent | Laser Cyan, Neon Crimson, Olympic Gold | HUD overlays, 3D stadium textures, video watermarks |
| `runcyra_monogram_monochrome.svg` | 512 x 512 | Obsidian rx=112 | Monochrome Slate (`#F8FAFC`, `#94A3B8`, `#64748B`) | 1-color laser engraving, metal plaque, legal footer |
| `runcyra_wordmark_transparent.svg` | 900 x 240 | Transparent | Laser Cyan with glow filter, White, Slate | Navigation bar header over background imagery |
| `runcyra_wordmark_monochrome.svg` | 900 x 240 | Transparent | Cool Slate (`#CBD5E1`, `#94A3B8`) | Monochrome print media, sponsor banner strips |

---

## 4. 26 Olympic & World Athletics Discipline Icons

All 26 discipline icons are constructed on a **64 x 64 px** grid (`viewBox="0 0 64 64"`), enclosed in an Obsidian rounded tile (`rx="14"`, fill `#070B19`, 1px border `rgba(255, 255, 255, 0.08)`), featuring category-specific ambient radial back-glows and telemetry badge indicators.

### 4.1 Sprints (`#39E9FF` Laser Cyan / `#06B6D4`)
| Discipline | Filename | Visual Motif & Geometry | UI Token Binding |
|---|---|---|---|
| **60m Sprint** | `sprint_60m.svg` | Explosive low-angle (45°) starting blocks exit, dual velocity streak lines | `accents.cyan_glow` (`#39E9FF`) |
| **100m Sprint** | `sprint_100m.svg` | Full upright flight phase, high lead knee, trailing kick toe-off, wind-shear vectors | `accents.cyan_glow` (`#39E9FF`) |
| **200m Sprint** | `sprint_200m.svg` | Dynamic bend runner banking into track curve with centrifugal lean | `accents.cyan_glow` (`#39E9FF`) |
| **400m Sprint** | `sprint_400m.svg` | Full 400m oval track stadium loop, start stagger ticks, apex straightaway runner | `accents.cyan_glow` (`#39E9FF`) |

### 4.2 Middle Distance (`#34D399` Emerald Mint / `#059669`)
| Discipline | Filename | Visual Motif & Geometry | UI Token Binding |
|---|---|---|---|
| **800m** | `middle_800m.svg` | Dual runners crossing the green break-line into inside rail | `accents.mint_glow` (`#34D399`) |
| **1500m** | `middle_1500m.svg` | Classic Olympic track bell lap icon with sound arcs and fluid runner stride | `accents.mint_glow` (`#34D399`) |
| **3000m** | `middle_3000m.svg` | Aerobic ECG cadence wave superimposed over endurance runner silhouette | `accents.mint_glow` (`#34D399`) |

### 4.3 Long Distance & Road (`#34D399` Emerald Mint / `#F59E0B` Gold)
| Discipline | Filename | Visual Motif & Geometry | UI Token Binding |
|---|---|---|---|
| **5000m** | `distance_5000m.svg` | Concentric track curves (12.5 laps) with pacing metronome indicator | `accents.mint_glow` (`#34D399`) |
| **10000m** | `distance_10000m.svg` | Infinity endurance track loop (`∞`) with center stamina diamond | `accents.mint_glow` (`#34D399`) |
| **Half Marathon** | `half_marathon.svg` | Rolling course elevation profile curve with 21.1 milestone marker | `accents.mint_glow` (`#34D399`) |
| **Marathon** | `marathon.svg` | Open highway road ribbon receding into horizon with rising sun and laurel victory sprigs | `accents.mint_glow` / `gold_deep` |

### 4.4 Hurdles & Steeplechase (`#FB923C` Radiant Orange / `#EA580C`)
| Discipline | Filename | Visual Motif & Geometry | UI Token Binding |
|---|---|---|---|
| **60m Hurdles** | `hurdles_60m.svg` | Indoor hurdle barrier with L-rocker counterweight base, horizontal trail leg snap | `accents.orange_glow` (`#FB923C`) |
| **100m Hurdles** | `hurdles_100m.svg` | Women's 0.838m hurdle barrier with streamlined lead leg extension and low arc | `accents.orange_glow` (`#FB923C`) |
| **110m Hurdles** | `hurdles_110m.svg` | Men's high hurdle (1.067m) uprights, deep forward chest dip flat over bar | `accents.orange_glow` (`#FB923C`) |
| **400m Hurdles** | `hurdles_400m.svg` | Curved track barrier with 13-stride rhythmic cadence stepping indicators | `accents.orange_glow` (`#FB923C`) |
| **3000m Steeplechase**| `steeplechase_3000m.svg` | Heavy solid timber beam barrier with foot plant and water pit ripple splash | `accents.orange_glow` / Cyan (`#39E9FF`) |

### 4.5 Jumps (`#FF31E3` Electric Magenta / `#A855F7` Royal Violet)
| Discipline | Filename | Visual Motif & Geometry | UI Token Binding |
|---|---|---|---|
| **Long Jump** | `long_jump.svg` | Runway line, 8m takeoff board, soaring airborne hang-style jumper reaching forward | `accents.magenta_glow` (`#FF31E3`) |
| **Triple Jump** | `triple_jump.svg` | Three distinct parabolic bounce arcs (Hop, Step, Jump) into sand pit | `accents.magenta_glow` (`#FF31E3`) |
| **High Jump** | `high_jump.svg` | Vertical upright standards, crossbar, and arched Fosbury Flop clearing bar onto mat | `accents.magenta_glow` (`#FF31E3`) |
| **Pole Vault** | `pole_vault.svg` | Deeply flexed fiberglass pole anchored in vault box with inverted athlete clearing bar | `accents.magenta_glow` (`#FF31E3`) |

### 4.6 Throws (`#F59E0B` Olympic Gold / `#D97706`)
| Discipline | Filename | Visual Motif & Geometry | UI Token Binding |
|---|---|---|---|
| **Shot Put** | `shot_put.svg` | Heavy solid iron sphere with specular shine, circle stop board, 34.92° sector cone | `accents.gold_glow` (`#FBBF24`) |
| **Discus Throw** | `discus_throw.svg` | Aerodynamic lens plate in flight with dual centrifugal rotation spin arcs | `accents.gold_glow` (`#FBBF24`) |
| **Hammer Throw** | `hammer_throw.svg` | Steel hammer ball connected via high-tension piano wire to triangular grip | `accents.gold_glow` (`#FBBF24`) |
| **Javelin Throw** | `javelin_throw.svg` | Slender Olympic javelin spear with metal point, cord grip, and ballistic flight path | `accents.gold_glow` (`#FBBF24`) |

### 4.7 Combined Events & Relays (`#38BDF8` Cyber Azure / `#2563EB`)
| Discipline | Filename | Visual Motif & Geometry | UI Token Binding |
|---|---|---|---|
| **Decathlon** | `decathlon_combined.svg` | Olympic multi-event shield surmounted by 10 stars (10 events) & Olympic flame | `accents.cyan_deep` / Gold |
| **4x100m Relay** | `relay_4x100m.svg` | Glowing metallic baton held in motion between receiving palm and thrusting hand | `accents.cyan_glow` (`#39E9FF`) |

---

## 5. Illustrations Suite

### 5.1 Mobile Splash Artwork (`splash_brand_artwork.svg`)
- **Native Dimensions:** `1080 x 1920 px` (standard 9:16 portrait mobile aspect ratio).
- **Aesthetic Structure:**
  - Ambient deep space glow (`#030712` -> `#070B19` -> `#0F2447`).
  - Atmospheric stadium floodlight cones illuminating center emblem.
  - Receding 3D perspective track lane lines converging toward center horizon.
  - Colossal RunCyra emblem with dual orbital dashed telemetry rings.
  - High-impact brand typography lockup: `RUNCYRA` (Barlow Condensed ExtraBold) + `ATHLETICS & PERFORMANCE` (Outfit Bold).
  - Bottom privacy credential pill: `3D TELEMETRY • LOCAL-FIRST • 100% PRIVATE`.
- **Integration Target:** Native iOS launch screen storyboard & Flutter Android splash layout.

### 5.2 Onboarding 3D Stadium Hero (`onboarding_hero.svg`)
- **Native Dimensions:** `800 x 600 px` (4:3 responsive card ratio).
- **Aesthetic Structure:**
  - Floodlit Olympic stadium at midnight under architectural canopy arch.
  - 8-lane tartan track surface with laser-cyan finish line gate displaying `00:09.58`.
  - Floating biomechanics HUD cards: Heart Rate (174 BPM with crimson sensor) and Top Velocity (11.64 M/S with cyan sensor).
  - Center Olympic beacon torch flame ascending above stadium.
  - World-class sprinter silhouette at apex stride with kinetic aura.
- **Integration Target:** Onboarding Page 1 (`onboarding_welcome_screen.dart`) and hero carousel.

### 5.3 Empty & Error State Illustrations Suite (`brand/illustrations/states/`)

Nine dedicated 360 x 260 px (`viewBox="0 0 360 260"`) vector illustrations designed for asynchronous state handling across all 36 screens (see [`../EMPTY_ERROR_STATES_KIT.md`](../EMPTY_ERROR_STATES_KIT.md) and [`../../../docs/EMPTY_ERROR_STATES_CHECKLIST.md`](../../../docs/EMPTY_ERROR_STATES_CHECKLIST.md)):

| Asset Filename | Visual Elements | Accent Tokens | Semantic Screen Binding |
|---|---|---|---|
| `empty_today_schedule.svg` | Rejuvenation pod, celestial track arch, calm HRV sine wave | Emerald Mint (`#34D399`) & Laser Cyan (`#39E9FF`) | `TodayScreen`, `RestDayView` |
| `empty_training_log.svg` | Dual tartan track starting blocks, laser alignment, chrono reticle | Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`) | `TrainingScreen`, `ActivityHistoryScreen` |
| `empty_map_conquest.svg` | Isometric 3D radar topography, sweeping cone, unclaimed hex turf | Laser Cyan (`#39E9FF`) & Royal Blue (`#3778FF`) | `MapScreen`, `TurfConquestScreen` |
| `empty_stats_analytics.svg` | Oscilloscope telemetry baseline, floating pace/km tags, reticle | Laser Cyan (`#39E9FF`) & Emerald Mint (`#34D399`) | `PersonalBestsScreen`, `AnalyticsScreen` |
| `empty_social_leaderboard.svg`| Stepped Olympic podium pedestals (1-2-3), gold laurel crown | Olympic Gold (`#F59E0B`) & Slate (`#94A3B8`) | `LeaderboardScreen`, `SocialFeedScreen` |
| `error_network_offline.svg` | Disconnected parabolic dish, fragmented signal waves, vault shield | Neon Crimson (`#FF4D6A`) & Laser Cyan (`#39E9FF`) | Offline Sync, Network Failure |
| `error_gps_signal.svg` | Orbital satellite body, interrupted beam rays, caution geo-pin | Amber Alert (`#FBBF24`) & Neon Crimson (`#FF3E55`) | GPS Tracking, Map Navigation |
| `error_hardware_sensor.svg` | Chest strap pod outline, broken ECG wave, BLE warning arcs | Neon Crimson (`#FF4D6A`) & Laser Cyan (`#39E9FF`) | Heart Rate Strap, BLE Stride Pod |
| `error_generic_failure.svg` | Fractured cyber hex core shield, warning diamond, reload loop | Neon Crimson (`#FF4D6A`) & Amber (`#F59E0B`) | System Exception, Cloud Sync Crash |

### 5.4 Onboarding 4-Step Carousel Vector Suite (`brand/illustrations/onboarding/`)

Four lightweight vector SVG illustrations engineered specifically for mobile first-run performance (strictly `< 4 KB` each, responsive `viewBox="0 0 320 240"`), documented in [`../ONBOARDING_FLOW_KIT.md`](../ONBOARDING_FLOW_KIT.md):

| Asset Filename | File Size | Accent Tokens | Narrative Theme & Visual Metaphor |
|---|---|---|---|
| `onboarding_step1_arena.svg` | **3.59 KB** | Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`) | **Step 1: Olympic Arena & 26 Disciplines:** Stadium canopy, floodlights, tartan track lanes converging on ascending Olympic flame cauldron. |
| `onboarding_step2_telemetry.svg` | **3.94 KB** | Laser Cyan (`#39E9FF`) & Emerald Mint (`#34D399`) | **Step 2: Biomechanical Precision:** Sprinter silhouette at apex stride, velocity HUD, heart rate monitor, sub-millisecond split pill (`00:09.58`). |
| `onboarding_step3_conquest.svg` | **3.63 KB** | Laser Cyan (`#39E9FF`) & Electric Magenta (`#FF31E3`) | **Step 3: Territory Conquest:** 3D radar topography, GPS beacon tower, claimed stadium sectors, club relay challenges. |
| `onboarding_step4_privacy.svg` | **3.99 KB** | Emerald Mint (`#34D399`) & Laser Cyan (`#39E9FF`) | **Step 4: Sovereign Privacy:** Cryptographic obsidian vault shield, padlock core, biometric DNA arcs, 100% offline sovereign data guarantee. |

### 5.5 Social Media Share Cards Suite (`brand/share/`)

Four master vector templates engineered for viral social sharing across Instagram, TikTok, Strava, and X/Twitter (documented in [`../SOCIAL_SHARE_KIT.md`](../SOCIAL_SHARE_KIT.md)):

| Asset Filename | Dimensions & Ratio | File Size | Accent Tokens | Narrative Theme & Domain |
|---|---|---|---|---|
| `share_card_photo_finish.svg` | 1080 x 1920 px (9:16 Stories) | **7.57 KB** | Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`) | **Photo-Finish Gate:** 2000 FPS slit-scan, 1/1000s finish wire, gold medal badge, wind gauge, reaction time, QR deep link. |
| `share_card_training_summary.svg` | 1080 x 1920 px (9:16 Stories) | **7.87 KB** | Emerald Mint (`#34D399`) & Laser Cyan (`#39E9FF`) | **Training Recap:** 400m track visualizer, 12.4 km distance, 48:20 duration, 03:54 pace, cadence & HR telemetry strip. |
| `share_card_personal_best.svg` | 1080 x 1080 px (1:1 Feed) | **6.83 KB** | Olympic Gold (`#FDE047`, `#F59E0B`, `#B45309`) | **Personal Best Milestone:** Olympic Gold laurel wreath, champion medal crest, 45.94s split, `-0.48s PB CRUSHED` delta pill. |
| `share_card_turf_conquest.svg` | 1080 x 1080 px (1:1 Feed) | **7.10 KB** | Laser Cyan (`#39E9FF`) & Electric Magenta (`#FF31E3`) | **Territory Conquest:** 3D isometric radar turf mesh, Sector 07 Zátopek, 02:34.2 split, sector champion crown badge. |

### 5.6 App Icons Suite (`brand/icons/`)

Seven vector SVG assets engineered for cross-platform app launcher identity across iOS 14–18+ and Android 8–15+ (documented in [`../APP_ICON_KIT.md`](../APP_ICON_KIT.md)):

| Asset Filename | Viewport / Dimensions | File Size | Theme / Target | Visual Construction & Technical Behavior |
|---|---|---|---|---|
| `android_adaptive_foreground.svg` | 108 x 108 dp | **2.07 KB** | Android Adaptive (API 26+) | Kinetic monogram "R", speed wings, Olympic diamond, and dynamic glow. All artwork strictly contained within the central 72dp circular safe zone. |
| `android_adaptive_background.svg` | 108 x 108 dp | **1.54 KB** | Android Adaptive (Dark) | Obsidian gradient canvas (`#070B19` to `#0F172A`) with 3 subtle radar timing rings (radii 28dp, 40dp, 50dp). |
| `android_adaptive_background_light.svg` | 108 x 108 dp | **1.18 KB** | Android Adaptive (Light) | Daylight porcelain gradient canvas (`#FFFFFF` to `#F1F5F9`) with slate radar cadence rings. |
| `android_monochrome_icon.svg` | 108 x 108 dp | **0.98 KB** | Android 13+ (Material You) | Flat single-color silhouette (`#FFFFFF`) on transparent background. Dynamically recolored by Android Monet engine based on user wallpaper. |
| `ios_app_icon_dark.svg` | 1024 x 1024 px | **3.46 KB** | iOS Dark Mode (Master) | Deep obsidian canvas, 2px specular luxury bevel rim, Laser Cyan & Olympic Crimson monogram, gold diamond apex. Strictly square, zero alpha. |
| `ios_app_icon_light.svg` | 1024 x 1024 px | **3.11 KB** | iOS Light Mode (Master) | Daylight porcelain canvas, calibrated ambient drop shadow, Daylight Azure & Olympic Rose monogram. Zero alpha. |
| `ios_app_icon_tinted.svg` | 1024 x 1024 px | **2.55 KB** | iOS 18 Tinted Mode | Neutral charcoal canvas (`#1C1C1E`) with two-tone grayscale luminance mask, dynamically recolored by iOS Springboard. |

### 5.7 Native Launch Screens Suite (`brand/launch-screens/`)

Four full-bleed native launch screens engineered for zero-flash cold boot and instant Flutter/Unity engine handoff:

| Asset Filename | Dimensions & Ratio | File Size | Platform & Theme | Visual Structure & Alignment |
|---|---|---|---|---|
| `launch_screen_android_dark.svg` | 1080 x 2400 px (9:20) | **3.56 KB** | Android 12+ Splash (Dark) | Obsidian canvas (`#030712`), 288dp circular icon window (192dp content), center typography lockup, and bottom sovereign engine watermark. |
| `launch_screen_android_light.svg`| 1080 x 2400 px (9:20) | **3.60 KB** | Android 12+ Splash (Light) | Porcelain daylight canvas (`#F8FAFC`), 288dp circle boundary, azure/rose monogram, and bottom system watermark. |
| `launch_screen_ios_dark.svg` | 1242 x 2688 px (9:19.5) | **3.90 KB** | iOS LaunchScreen (Dark) | Deep obsidian canvas with tartan perspective track lines, centered hero monogram (Y=44.6% matching Flutter onboarding hero), and Dynamic Island safe clearance. |
| `launch_screen_ios_light.svg` | 1242 x 2688 px (9:19.5) | **3.92 KB** | iOS LaunchScreen (Light) | Daylight porcelain canvas with subtle track perspective, halo rings, and calibrated daylight monogram. |

### 5.8 App Store Preview Video Keyframe Suite (`brand/preview-video/`)

Seven master 9:16 portrait vector storyboard keyframes engineered for the 30-second 60 FPS App Store and Google Play video production (documented in [`../APP_PREVIEW_VIDEO_STORYBOARD.md`](../APP_PREVIEW_VIDEO_STORYBOARD.md)):

| Asset Filename | Dimensions & Ratio | File Size | Narrative Scene & Timecode | Visual Construction & Key Elements |
|---|---|---|---|---|
| `scene1_hook_ignition.svg` | 1080 x 1920 px (9:16) | **5.92 KB** | Scene 01 (00:00–03.5s) | Sovereign monogram ignition, supersonic speed wings, gold diamond flare, radial stadium radar grid. |
| `scene2_telemetry_hud.svg` | 1080 x 1920 px (9:16) | **9.66 KB** | Scene 02 (03.5–08.0s) | Dynamic Island Live Activity expansion, tabular 1/1000s split timer, 174 BPM Zone 4 heart rate, cadence radar. |
| `scene3_gps_conquest.svg` | 1080 x 1920 px (9:16) | **7.72 KB** | Scene 03 (08.0–12.5s) | 3D isometric satellite radar topography, GPS RTK sprint route, Sector 07 claimed hexagonal shockwave. |
| `scene4_stadium_photo_finish.svg` | 1080 x 1920 px (9:16) | **7.39 KB** | Scene 04 (12.5–17.5s) | Photoreal 3D Olympic stadium, 2000 FPS slit-scan laser wire, World Athletics video referee verdict pill. |
| `scene5_personal_best.svg` | 1080 x 1920 px (9:16) | **8.82 KB** | Scene 05 (17.5–22.0s) | Olympic gold laurels milestone burst, 3D muscle load atlas heatmaps, circadian recovery dial (96%). |
| `scene6_social_relay.svg` | 1080 x 1920 px (9:16) | **8.36 KB** | Scene 06 (22.0–26.5s) | 1080x1920 Stories share card generator, slit-scan photo finish, verified QR deep-link badge (`runcyra://share/rf-958`). |
| `scene7_sovereign_cta.svg` | 1080 x 1920 px (9:16) | **7.72 KB** | Scene 07 (26.5–30.0s) | Monolithic App Icon hero resolve, "Ignite Your Apex" CTA, App Store & Google Play badges, 100% Offline Vault seal. |

### 5.9 Year-in-Review Story Cards Suite (`brand/year-in-review/`)

Seven master 1080x1920 portrait vector cards engineered for the annual Wrapped retrospective and viral social sharing (documented in [`../YEAR_IN_REVIEW_KIT.md`](../YEAR_IN_REVIEW_KIT.md)):

| Asset Filename | Dimensions & Ratio | File Size | Narrative Chapter & Domain | Visual Construction & Key Metrics |
|---|---|---|---|---|
| `review_card_01_annual_volume.svg` | 1080 x 1920 px (9:16) | **10.42 KB** | Chapter 01 (Annual Volume) | 2,842.6 km logged, 348 hours active, +24,850m elevation climbed, 284k kcal metabolic work output. |
| `review_card_02_personal_bests.svg` | 1080 x 1920 px (9:16) | **10.20 KB** | Chapter 02 (Personal Bests) | 14 new all-time PRs, Olympic gold laurel wreath, 100m in 00:09.58 (-0.48s delta), WA Class A Elite status. |
| `review_card_03_training_streaks.svg` | 1080 x 1920 px (9:16) | **12.95 KB** | Chapter 03 (Consistency) | 64-day unbroken active streak, 365-day density matrix heatmap, Dawn Warrior chronotype (06:14 AM). |
| `review_card_04_top_discipline.svg` | 1080 x 1920 px (9:16) | **9.39 KB** | Chapter 04 (Discipline) | 100m Sprint specialization (62.4%), 1,284 World Athletics points, 11.64 m/s peak velocity, 108ms contact. |
| `review_card_05_territory_conquest.svg` | 1080 x 1920 px (9:16) | **10.77 KB** | Chapter 05 (Territory) | 38 stadium sectors claimed, 14 regional crowns, Emil Zátopek arena dominance (84.2%), club relay hegemony. |
| `review_card_06_biometric_readiness.svg`| 1080 x 1920 px (9:16) | **9.41 KB** | Chapter 06 (Biometrics) | 88.6% annual readiness score, 42 BPM resting HR bradycardia, 94 ms HRV peak (+18% YoY), 142 cryo sessions. |
| `review_card_07_apex_persona.svg` | 1080 x 1920 px (9:16) | **10.62 KB** | Chapter 07 (Apex Persona) | "Supersonic Sovereign" archetype, quad metric summary, scannable QR deep link (`runcyra://review/2026`). |

---

## 6. Vector Asset QA Checklist

Before committing or releasing new vector assets into the RunCyra codebase, every asset must pass this automated & visual QA checklist:

| Check Item | Acceptance Criteria | Pass/Fail Standard |
|---|---|---|
| **1. Well-Formed XML** | Must be 100% valid XML. Tested via `xml.etree.ElementTree.fromstring()`. | **PASS** (Zero XML parser errors allowed). |
| **2. Scalable ViewBox** | Must declare valid `viewBox="0 0 W H"` matching native aspect ratio. No hardcoded width/height without viewBox. | **PASS** (`viewBox` required on root `<svg>`). |
| **3. Token Palette Fidelity** | Hex codes and RGB values must strictly map to `tokens.json`. No unvetted random colors. | **PASS** (Obsidian `#030712`/`#070B19`, Cyan `#39E9FF`, Crimson `#FF3E55`, Gold `#F59E0B`, Mint `#34D399`, Orange `#FB923C`, Magenta `#FF31E3`). |
| **4. Stroke Caps & Joins** | Athletic action paths must specify `stroke-linecap="round"` and `stroke-linejoin="round"`. | **PASS** (Eliminates ugly sharp pixel clipping). |
| **5. File Size Ceiling** | - Icons (64x64): `< 4 KB` each.<br>- Logos: `< 8 KB` each.<br>- Illustrations: `< 20 KB` each. | **PASS** (Current average icon size: ~1.8 KB). |
| **6. Contrast Ratio (APCA / WCAG)** | Foreground graphics against background tile must achieve at least 4.5:1 contrast for micro details and 3:1 for large silhouettes. | **PASS** (White `#F8FAFC` against `#070B19` yields > 18:1 contrast). |
| **7. Multi-Density Crispness** | Renders crisply without blurring at 1x, 2x, 3x, and downscaled to 24px in Flutter UI chips. | **PASS** (Base grid aligns to integer pixels). |
| **8. English-First Semantic Tags** | All filenames, SVG `id` attributes, and text elements must use English-first naming convention. | **PASS** (e.g. `hurdles_110m.svg`, not `prekazky_110m.svg`). |

---

## 7. Developer Integration Guide (Flutter)

### 7.1 Loading a Discipline Icon
Use Flutter's `flutter_svg` package:

```dart
import 'package:flutter_svg/flutter_svg.dart';

Widget buildDisciplineBadge(String disciplineKey) {
  // Map internal discipline name to asset filename
  final assetPath = 'design-system/runcyra-athletics/brand/disciplines/$disciplineKey.svg';

  return SvgPicture.asset(
    assetPath,
    width: 48,
    height: 48,
    semanticsLabel: '$disciplineKey icon',
  );
}
```

### 7.2 Loading Logos with Semantic Sizing
```dart
// Mobile Navigation Bar Header Wordmark
SvgPicture.asset(
  'design-system/runcyra-athletics/brand/logos/runcyra_wordmark_transparent.svg',
  height: 36,
  fit: BoxFit.contain,
  semanticsLabel: 'RunCyra Athletics Logo',
);

// Profile Avatar or Splash Badge
SvgPicture.asset(
  'design-system/runcyra-athletics/brand/logos/runcyra_logo_monogram.svg',
  width: 96,
  height: 96,
);
```

### 7.3 Light Mode Support
When the user toggles a light theme (or when generating printable summary cards / PDF exports):
```dart
final isLight = Theme.of(context).brightness == Brightness.light;
final logoPath = isLight
    ? 'design-system/runcyra-athletics/brand/logos/runcyra_logo_light.svg'
    : 'design-system/runcyra-athletics/brand/logos/runcyra_logo_wordmark.svg';
```

### 7.4 Rendering State Illustrations in `CyraEmptyState` & `CyraErrorState`
```dart
// Empty State with SVG Illustration
CyraEmptyState(
  title: 'Schedule Clear // Rest Mode',
  message: 'Your training ledger is clear today. Rest, recover, or initiate an ad-hoc session.',
  variant: CyraEmptyVariant.todaySchedule,
  primaryActionLabel: 'Start Quick Workout',
  onPrimaryAction: () => launchQuickWorkout(),
);

// Error State with Dedicated Retry Action
CyraErrorState(
  title: 'GPS Telemetry Lost',
  message: 'Satellite positioning degraded or location permission disabled.',
  variant: CyraErrorVariant.gpsSignal,
  errorCode: 'ERR_GPS_FIX_408',
  retryLabel: 'Calibrate GPS / Retry',
  onRetry: () => reacquireGpsFix(),
);
```

### 7.5 Rendering Onboarding Carousel Slides
```dart
// Step 1: Olympic Arena Slide Visual
SvgPicture.asset(
  'design-system/runcyra-athletics/brand/illustrations/onboarding/onboarding_step1_arena.svg',
  width: 320,
  height: 240,
  fit: BoxFit.contain,
  semanticsLabel: 'Olympic Arena with 26 Track and Field Events',
);
```

### 7.6 Rendering & Exporting Social Share Cards
```dart
// Exporting a high-resolution 1080x1920 Story card for Instagram
SocialShareController.shareSportsResult(
  imageFile: generatedCardPngFile,
  deepLinkUrl: 'runcyra://share/rf-958',
  resultTitle: 'Alexander Vance – 100m Sprint Gold (00:09.58)',
);
```

### 7.7 Motion & Kinetic Integration
All vector assets, illustrations, and status indicators must follow the kinetic specifications defined in [`../MOTION_KIT.md`](../MOTION_KIT.md):
- **Illustration Entrances:** Scale `0.94` -> `1.0` with fade `0.0` -> `1.0` over `AppMotion.medium` (400ms) with `AppCurves.emphasized`.
- **Badge/Icon Taps:** Press-down scale `0.96` over `AppMotion.micro` (120ms) paired with `HapticFeedback.selectionClick()`.
- **Skeleton Shimmer Sweeps:** 1400ms linear 20° diagonal gradient sweep across asset placeholder bounds.
- **Milestone Celebrations:** Staggered scale pop (`AppCurves.springy`) paired with dual `HapticFeedback.heavyImpact()`.
- **Reduced Motion Compliance:** When `AppMotion.reduced(context)` is active, all dynamic spring scale and entrance transitions resolve immediately to static opacity cuts.

### 7.8 Dual-Theme (Dark/Light) Asset Pairing
All vector brand assets must adhere to the theming architecture specified in [`../DARK_MODE_KIT.md`](../DARK_MODE_KIT.md):
- **Logos & Monograms:**
  - Obsidian Dark: `runcyra_logo_monogram.svg` / `runcyra_logo_wordmark.svg`
  - Olympic Daylight: `runcyra_monogram_light.svg` / `runcyra_logo_light.svg`
  - Transparent & Overlays: `runcyra_monogram_transparent.svg` / `runcyra_wordmark_transparent.svg`
- **26 Discipline Icons:**
  - In dark mode, rendered with neon accent or cyan glow (`#39E9FF`).
  - In light mode, dynamically tinted via `ColorFilter.mode(AppTheme.textPrimary, BlendMode.srcIn)` or calibrated deep category accents (`#0284C7`, `#059669`, `#D97706`).
- **State Illustrations:**
  - In light mode, state illustrations in `brand/illustrations/states/` are wrapped in elevated `CyraCard` or paired with daylight soft radial gradients to guarantee contrast against white canvas.

### 7.9 Accessibility & Inclusive Asset Standards
All vector SVG brand assets must adhere to the accessibility architecture specified in [`../ACCESSIBILITY_KIT.md`](../ACCESSIBILITY_KIT.md) and [`../../../docs/ACCESSIBILITY_CHECKLIST.md`](../../../docs/ACCESSIBILITY_CHECKLIST.md):
- **Screen Reader Semantics:** Purely decorative vectors and background artwork must be wrapped in `ExcludeSemantics`. Actionable icons (e.g. discipline badges, share buttons) must declare a concise, descriptive `semanticsLabel` (e.g. `'100m Sprint discipline, Personal best: 9.58s'`).
- **Scalable ViewBox Integrity:** All SVGs must declare proportional `viewBox="0 0 W H"` without hardcoded pixel constraints to scale cleanly under 200% Dynamic Type and varied device pixel ratios.
- **Contrast of Graphic Glyphs:** Icon strokes and glyphs must achieve at least 3:1 graphical contrast against the container card surface in both Dark and Light themes.
- **Minimum Hit Bounds:** Any interactive SVG badge or icon container must enforce minimum $44 \times 44\text{ dp}$ hit bounds (with $\ge 48\times 48\text{ dp}$ for critical workout triggers).

### 7.10 Notification Badges & Telemetry Icon Standards
All vector badges and iconography integrated into push notifications and in-app HUD banners must follow the specifications defined in [`../NOTIFICATION_KIT.md`](../NOTIFICATION_KIT.md):
- **Leading Badge Container:** $40 \times 40\text{ dp}$ squircle tile with 1px specular highlight rim (`rgba(255, 255, 255, 0.08)`) and category-specific ambient drop glow (Training Cyan `#39E9FF`, Gold `#F59E0B`, Crimson `#FF3E55`, Mint `#34D399`).
- **Monochrome System Push Glyphs:** For Android status bar notification icons, glyphs must be exported as pure monochrome white (`#FFFFFF`) on transparent background at `24x24 px` (drawable-mdpi to xxxhdpi).
- **APNs Attachment Thumbnails:** Rich push notification image attachments for personal bests and turf captures map directly to the vector share cards in `brand/share/`.

### 7.11 Ambient Widget & Wearable Vector Asset Specifications
All vector assets rendered across iOS Live Activities, Dynamic Island, Android widgets, and watch complications must comply with [`../WIDGETS_KIT.md`](../WIDGETS_KIT.md):
- **Dynamic Island Pacer Glyphs:** 24x24 px vector chevrons and discipline monograms optimized for compact hardware cutouts with zero pixel aliasing.
- **Apple Watch & Wear OS Complication Templates:** Single-channel alpha masks exported at 32x32 px (circular) and 18x18 px (corner) with programmatic tinting.
- **Android Widget App Launcher Badges:** 48x48 px discipline badges rendered with specular obsidian tiles and high-contrast foreground strokes meeting WCAG AAA requirements against custom home screen wallpapers.

### 7.12 App Icon & Native Launch Screen Integration
All app launcher icons and cold-boot splash screen assets must comply with [`../APP_ICON_KIT.md`](../APP_ICON_KIT.md) and [`../../../docs/APP_ICON_LAUNCH_CHECKLIST.md`](../../../docs/APP_ICON_LAUNCH_CHECKLIST.md):
- **Android Adaptive XML:** Declare `android_adaptive_foreground.svg` and `android_adaptive_background.svg` in `mipmap-anydpi-v26/ic_launcher.xml` with `android_monochrome_icon.svg` as the themed icon layer.
- **iOS 18 Asset Catalog:** Export master 1024x1024 px PNGs for Dark (`ios_app_icon_dark.svg`), Light (`ios_app_icon_light.svg`), and Tinted (`ios_app_icon_tinted.svg`) modes with zero alpha channel.
- **Splash API & Zero-FOIT:** Set `windowSplashScreenBackground` to `#030712` (dark) / `#F8FAFC` (light) with `launch_screen_android_dark.svg` / `launch_screen_android_light.svg` to guarantee seamless 300ms transition into Flutter's `WelcomeOnboardingScreen` without display flashes.

### 7.13 App Preview Video & Motion Production Integration
All video assets, animated cutscenes, and marketing trailers must adhere to [`../APP_PREVIEW_VIDEO_STORYBOARD.md`](../APP_PREVIEW_VIDEO_STORYBOARD.md) and [`../MOTION_KIT.md`](../MOTION_KIT.md):
- **Frame-Accurate 60 FPS Export:** Master sequence rendered at 1080x1920 or 1290x2796 using ProRes 422 HQ / H.264 High Profile Level 4.2+, exactly 1800 frames (30.00s runtime).
- **Storyboard Visual Fidelity:** Keyframe SVGs in `brand/preview-video/` (`scene1_hook_ignition.svg` through `scene7_sovereign_cta.svg`) dictate precise UI screen states, lighting glows, and tabular typography layouts.
- **Bilingual Subtitle Parity:** English canonical titles paired with Czech subtitles (`app_cs.arb` keys `videoCaptionHook` through `videoCaptionCta`) for localized App Store and Google Play video submissions.

### 7.14 Year-in-Review & Apex Ledger Integration
All annual Wrapped retrospective cards and sharing features must comply with [`../YEAR_IN_REVIEW_KIT.md`](../YEAR_IN_REVIEW_KIT.md) and [`../SOCIAL_SHARE_KIT.md`](../SOCIAL_SHARE_KIT.md):
- **Story Safe Zones:** 1080x1920 SVG assets in `brand/year-in-review/` (`review_card_01_annual_volume.svg` through `review_card_07_apex_persona.svg`) enforce top 150px and bottom 220px margins for Instagram Stories and TikTok reply UI.
- **Auto-Advance & Inspection:** In-app story viewer enforces a 15-second progress ticker per slide with touch-and-hold pause mechanics.
- **Deep Link QR Verification:** Card 7 features a cryptographically authenticated QR code pointing to `runcyra://review/<year>` for peer verification of athletic accomplishments.
