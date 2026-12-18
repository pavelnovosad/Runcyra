# RunCyra Athletics – Social Share Kit
## Sports Results Cards, Vector Blueprints, Safe Zones & Viral Deep Linking

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `design-system/runcyra-athletics/MASTER.md` & `tokens.json`  
> **Target Audience:** Flutter Frontend Engineering Team, Visual Designers, Social Media QA  
> **Governing Mandate:** English-First (Canonical source across all share cards and deep-link metadata; Czech translations in `app_cs.arb`).  
> **Related Implementations:** [`../../lib/services/share/shareable_athlete_card_service.dart`](../../lib/services/share/shareable_athlete_card_service.dart)

---

## 1. Executive Summary & Design Vision

In competitive sports, athletic achievement is inherently communal. When an athlete breaks a personal best, clocks a photo-finish sub-10s split, or captures a stadium sector, sharing that milestone must feel like presenting an **Olympic medal certificate** rather than exporting a generic spreadsheet screenshot.

The **RunCyra Social Share Kit** bridges sports science precision with high-impact cyber luxury:
- **Zero Generic Watermarks:** Clean, cryptographic, Olympic-grade telemetry layouts.
- **Two Canonical Aspect Ratios:** **9:16 Vertical Stories** (1080×1920) for Instagram Stories, TikTok, Snapchat, and WhatsApp; **1:1 Square Feed** (1080×1080) for Instagram Feed, Strava, X/Twitter, and Facebook.
- **Phone-to-Phone Deep Linking:** Every card embeds a scannable branded QR code and a deep link (`runcyra://share/<id>`) allowing peers to verify the result directly in RunCyra's 3D engine.
- **Photographic Contrast Shielding:** Automatic duotone and obsidian scrim layers guarantee that user-uploaded training photos never compromise typography legibility (WCAG AAA).

---

## 2. Card Typology & Storyboards

Four canonical card types are established across vertical and square formats:

| Card Type | Canvas Ratio | Primary Visual Focus | Dominant Accent Tokens | Target Discipline & Domain |
|---|---|---|---|---|
| **A. Photo-Finish Slit-Scan** | 9:16 (1080×1920) | 2000 FPS slit-scan gate, 1/1000s finish line wire, position badge | Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`) | 100m, 200m, Hurdles, Track Sprint Finals |
| **B. Training Summary Recap** | 9:16 (1080×1920) | 400m stadium track loop, big 3 metrics (Distance, Time, Pace), cadence/HR strip | Emerald Mint (`#34D399`) & Laser Cyan (`#39E9FF`) | Speed intervals, Tempo runs, Long runs |
| **C. Personal Best (PB) Milestone** | 1:1 (1080×1080) | Olympic Gold laurel wreath, champion medal crest, delta improvement pill | Olympic Gold (`#F59E0B`, `#FDE047`) | Lifetime PBs, Club records, World Athletics standards |
| **D. Territory Conquest / Turf Duel** | 1:1 (1080×1080) | 3D isometric hexagonal radar mesh, claimed turf pin, sector split | Laser Cyan (`#39E9FF`) & Electric Magenta (`#FF31E3`) | Track sector captures, club challenges, duels |

---

## 3. Format Specifications & Safe Zones

To ensure cards render perfectly across Instagram, TikTok, Facebook, and messaging apps without UI elements being obscured by platform headers or reply bars, all assets strictly adhere to these safe zones:

### 3.1 9:16 Vertical Stories (1080 × 1920 px)

```
┌────────────────────────────────────────────────────────┐  Y = 0
│       PLATFORM HEADER SAFE ZONE (Top 180 px)           │
│   (Instagram username, story progress bars, close X)   │
├────────────────────────────────────────────────────────┤  Y = 180 (Safe Top)
│                                                        │
│   [ RUNCYRA BRAND BAR ]          [ DISCIPLINE BADGE ]  │
│                                                        │
│   ┌────────────────────────────────────────────────┐   │
│   │                                                │   │
│   │           HERO VISUAL / 3D GRAPHIC             │   │
│   │          (Slit-Scan Viewport or Track HUD)     │   │
│   │                                                │   │
│   └────────────────────────────────────────────────┘   │
│                                                        │
│              GIANT METRIC (Barlow 160px)               │
│                  "00:09.58"  or  "12.4 KM"             │
│                                                        │
│   ┌────────────────────────────────────────────────┐   │
│   │ [ METRIC CARD 1 ]  [ METRIC 2 ]  [ METRIC 3 ]  │   │
│   └────────────────────────────────────────────────┘   │
│                                                        │
│   [ ATHLETE SIGNATURE CARD ]                           │
│   [ VERIFICATION FOOTER: QR + runcyra://share/<id> ]   │
│                                                        │
├────────────────────────────────────────────────────────┤  Y = 1720 (Safe Bottom)
│      PLATFORM INTERACTION SAFE ZONE (Bottom 200 px)    │
│       (Story reply box, swipe-up link, reaction bar)   │
└────────────────────────────────────────────────────────┘  Y = 1920
```

- **Canvas Dimensions:** `1080 x 1920 px`
- **Top Safe Margin:** `180 px` (No critical branding or text above Y=180).
- **Bottom Safe Margin:** `200 px` (No interactive text, QR code, or signatures below Y=1720).
- **Side Margins:** `90 px` on left and right (Active content width = `900 px`).

---

### 3.2 1:1 Square Feed (1080 × 1080 px)

```
┌────────────────────────────────────────────────────────┐  Y = 0
│  MARGIN (70 px)                                        │
│   ┌────────────────────────────────────────────────┐   │
│   │ [ RUNCYRA BRAND BAR ]       [ MILESTONE BADGE ]│   │
│   │                                                │   │
│   │            CENTER OLYMPIC CREST /              │   │
│   │            ISOMETRIC CONQUEST RADAR            │   │
│   │                                                │   │
│   │          GIANT SPLIT METRIC (Barlow 140px)     │   │
│   │             "45.94"  or  "02:34.2"             │   │
│   │                                                │   │
│   │           [ DELTA IMPROVEMENT PILL ]           │   │
│   │                                                │   │
│   │ [ ATHLETE SIGNATURE & VENUE METADATA ]         │   │
│   │ [ QR CODE + DEEP LINK: runcyra://share/<id> ]  │   │
│   └────────────────────────────────────────────────┘   │
│  MARGIN (70 px)                                        │
└────────────────────────────────────────────────────────┘  Y = 1080
```

- **Canvas Dimensions:** `1080 x 1080 px`
- **Uniform Margins:** `70 px` on all 4 sides (Active content canvas = `940 x 940 px`).

---

## 4. Vector Asset Suite (`brand/share/`)

Four master SVG template blueprints have been created in `brand/share/` (strictly `< 8 KB` each):

| Filename | Native Dimensions | File Size | Theme & Accent Tokens | Description |
|---|---|---|---|---|
| `share_card_photo_finish.svg` | 1080 x 1920 px | **7.57 KB** | Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`) | Slit-scan gate, 1/1000s finish wire, gold medal badge, wind gauge (`+0.9 m/s`), reaction time, QR deep link. |
| `share_card_training_summary.svg` | 1080 x 1920 px | **7.87 KB** | Emerald Mint (`#34D399`) & Laser Cyan (`#39E9FF`) | 400m stadium track visualizer, 12.4 km distance, 48:20 duration, 03:54 pace, cadence & HR telemetry strip. |
| `share_card_personal_best.svg` | 1080 x 1080 px | **6.83 KB** | Olympic Gold (`#FDE047`, `#F59E0B`, `#B45309`) | Olympic Gold laurel wreath, champion crest, 45.94s 400m hurdles record, `-0.48s PB CRUSHED` delta pill. |
| `share_card_turf_conquest.svg` | 1080 x 1080 px | **7.10 KB** | Laser Cyan (`#39E9FF`) & Electric Magenta (`#FF31E3`) | 3D isometric hexagonal radar topography, Sector 07 Zátopek, 02:34.2 split, sector champion crown badge. |

*(All files live in `design-system/runcyra-athletics/brand/share/` and are validated for 100% pure XML parsing.)*

---

## 5. User Photo Treatment & Brand Filter Guidelines

When an athlete attaches a personal camera photo (e.g., crossing the finish line, podium selfie, or stadium track view) as the card background, the rendering engine must apply the following automated treatments to protect brand identity and WCAG AAA readability:

### 5.1 Cropping & Aspect Ratio
- **Stories (9:16):** Center-weighted vertical crop (`BoxFit.cover`), with top 35% bias to prevent cutting off the athlete's face.
- **Feed (1:1):** Center-square crop (`BoxFit.cover`).

### 5.2 Obsidian Contrast Scrim (Mandatory)
A dual-layer dark gradient overlay is placed between the user's photo and the typography:
```css
/* Linear Obsidian Scrim */
background: linear-gradient(
  180deg,
  rgba(3, 7, 18, 0.75) 0%,     /* Header clearspace */
  rgba(7, 11, 25, 0.55) 40%,    /* Subject illumination */
  rgba(7, 11, 25, 0.88) 75%,    /* Telemetry metrics backdrop */
  rgba(3, 7, 18, 0.98) 100%     /* Verification footer backdrop */
);
```

### 5.3 Cyber Duotone Tint (Optional Filter Mode)
Athletes can toggle the "Cyber-Athletics Filter":
- **Shadows (`0% - 30%` luminosity):** Mapped to Deep Obsidian (`#030712`).
- **Midtones (`30% - 70%` luminosity):** Mapped to Slate Navy (`#0F172A`).
- **Highlights (`70% - 100%` luminosity):** Tinted with Laser Cyan (`#39E9FF`) for speed sessions, or Olympic Gold (`#F59E0B`) for race medals.
- **Film Grain:** 3% monochromatic noise texture to eliminate color banding on OLED screens.

---

## 6. Integration Prescription: Deep Links, QR Code & Native Share Sheet

### 6.1 Deep Link Architecture
Every shared card includes a deterministic, offline-capable URI schema:

```
runcyra://share/<resource_type>-<id>
```

#### Supported Deep Link Resource Identifiers:
- `runcyra://share/rf-958`: Race Finish #958 (opens 3D photo-finish replay).
- `runcyra://share/act-1024`: Training Activity #1024 (opens interactive cadence/elevation HUD).
- `runcyra://share/pb-400h`: Personal Best for 400m Hurdles (opens trophy cabinet).
- `runcyra://share/turf-07`: Track Sector #07 (opens 3D radar turf conquest map).

#### Universal Web Fallback:
For recipients who do not have RunCyra installed, the link maps automatically via Universal Links / App Links:
```
https://runcyra.com/share/<resource_type>-<id>
```
The web link displays a responsive web card with a 1-click button to download RunCyra from the App Store / Google Play.

---

### 6.2 QR Code Specification
- **Placement:** Embedded within the bottom verification card.
- **Dimensions:** 112 x 112 px (Stories) / 56 x 56 px (Feed).
- **Design Tokens:** Pure white tile (`#FFFFFF`) with deep obsidian markers (`#030712`) and center cyan/mint/gold brand node.
- **Encoded Payload:** `https://runcyra.com/share/<id>` (scannable by native iOS/Android camera without requiring an app).

---

### 6.3 Native Share Sheet Integration (Flutter)

Exporting and sharing a card is a core UX workflow. Engineers shall use the `share_plus` package wrapped in RunCyra's tactile feedback pipeline:

```dart
// lib/services/share/social_share_controller.dart
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

class SocialShareController {
  static Future<void> shareSportsResult({
    required File imageFile,
    required String deepLinkUrl,
    required String resultTitle,
  }) async {
    // 1. Trigger athletic tactile haptic impulse
    HapticFeedback.mediumImpact();

    // 2. Formulate canonical share text
    final shareMessage = '$resultTitle\nVerified on RunCyra: $deepLinkUrl';

    // 3. Invoke native OS Share Sheet (iOS UIActivityViewController / Android Intent)
    await Share.shareXFiles(
      [XFile(imageFile.path)],
      text: shareMessage,
      subject: resultTitle,
    );
  }
}
```

---

## 7. Canonical Copywriting & Localization Dictionary

This table defines all string keys for `app_en.arb` and `app_cs.arb`:

| ARB Key | Canonical English (`app_en.arb`) | Czech Translation (`app_cs.arb`) | Usage Location |
|---|---|---|---|
| `share_btn_export` | "Share Result" | "Sdílet výsledek" | Primary CTA in workout details |
| `share_format_story` | "Instagram Story (9:16)" | "Příběh na Instagram (9:16)" | Format selector |
| `share_format_feed` | "Square Feed (1:1)" | "Čtvercový příspěvek (1:1)" | Format selector |
| `share_badge_photo_finish` | "OFFICIAL SLIT-SCAN PHOTO-FINISH" | "OFICIÁLNÍ CÍLOVÁ KAMERA" | Card A overline |
| `share_badge_training_recap`| "TRAINING LOG RECAP" | "PŘEHLED TRÉNINKU" | Card B overline |
| `share_badge_personal_best` | "NEW PERSONAL BEST // RECORD" | "NOVÝ OSOBNÍ REKORD" | Card C overline |
| `share_badge_turf_claimed`  | "TERRITORY CONQUEST // TURF CLAIMED"| "DOBÝVÁNÍ ÚZEMÍ // SEKTOR OBSAZEN" | Card D overline |
| `share_gold_medal` | "GOLD MEDAL" | "ZLATÁ MEDAILA" | Card A position 1 |
| `share_silver_medal` | "SILVER MEDAL" | "STŘÍBRNÁ MEDAILA" | Card A position 2 |
| `share_bronze_medal` | "BRONZE MEDAL" | "BRONZOVÁ MEDAILA" | Card A position 3 |
| `share_legal_wind` | "LEGAL RECORD" | "REGULÉRNÍ VÍTR" | Wind gauge indicator |
| `share_reaction_burst` | "OPTIMAL BLOCK BURST" | "OPTIMÁLNÍ VÝBĚH Z BLOKŮ" | Reaction time label |
| `share_pb_crushed` | "{delta}S PB CRUSHED" | "PŘEKONÁNÍ PB O {delta} S" | Card C improvement pill |
| `share_sector_champ` | "★ NEW SECTOR CHAMPION" | "★ NOVÝ ŠAMPION SEKTORU" | Card D status pill |
| `share_verify_hint` | "VERIFY OFFICIAL SPLIT & 3D TELEMETRY"| "OVĚŘIT MEZIČAS A 3D TELEMETRII" | Footer text |
| `share_offline_vault` | "LOCAL VAULT STANDALONE • 100% PRIVATE" | "LOKÁLNÍ TREZOR • 100% SOUKROMÉ" | Footer subtext |

---

## 8. QA Verification Checklist

Before publishing or promoting social share cards to production:

- [ ] **XML Integrity:** All 4 SVG templates parse with 0 errors via `xml.etree.ElementTree`.
- [ ] **Strict File Size Budget:** All 4 share SVGs are strictly `< 8.0 KB` (Current: 6.83 KB, 7.57 KB, 7.87 KB, 7.10 KB).
- [ ] **Safe Zone Verification:** Tested on iPhone 16 Pro Max (Dynamic Island) and Google Pixel 9. No text clipped under top 180px or bottom 200px.
- [ ] **Contrast Compliance:** All typography passes WCAG AAA (> 7:1) over dark obsidian backgrounds.
- [ ] **Deep Link Routing:** Tapping `runcyra://share/<id>` in Safari / Chrome correctly wakes the app and opens the corresponding session view.
- [ ] **QR Code Scan Test:** Physical camera scan from 30 cm distance instantly resolves `https://runcyra.com/share/<id>`.
- [ ] **Native Haptics:** Exporting a card triggers `HapticFeedback.mediumImpact()` prior to presenting the OS share sheet.
