# RunCyra Athletics – App Preview Video Storyboard
## 30-Second App Store & Google Play Preview Video Specification (60 FPS, Cyber-Athletics Luxury)

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** [`MASTER.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/MASTER.md), [`MOTION_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/MOTION_KIT.md), [`APP_ICON_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/APP_ICON_KIT.md), [`STORE_LAUNCH_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/docs/STORE_LAUNCH_KIT.md)  
> **Target Platforms:** Apple App Store (iOS 18+ App Preview), Google Play Store (Promo Video & YouTube Shorts)  
> **Target Video Runtime:** Exactly **30.00 seconds** (1800 frames @ 60 FPS)  
> **Master Resolution:** $1080\times 1920\text{ px}$ (9:19.5 canvas with 9:16 safe title margins) / $1290\times 2796\text{ px}$ 4K ProRes 422 HQ  
> **Language Standard:** English-First (Canonical UI & typography) with complete Czech subtitles for localized store listings  

---

## 1. Executive Summary & Conversion Strategy

The **30-Second App Store Preview Video** is the single highest-leverage conversion asset in the RunCyra digital presence. Elite athletes, sprinters, and coaches make a download decision within the first **3 seconds** of playback.

The video is engineered around a 7-phase athletic arc:
1. **The Sovereign Hook (0.0s – 3.5s):** Instant ignition from cold obsidian darkness. Monolithic monogram "R" ignites with supersonic speed wings, establishing an Olympic luxury pedigree.
2. **Live Biometric Telemetry (3.5s – 8.0s):** Demonstrates real-time 1/1000s sprint timing, Dynamic Island Live Activity expansion, and anaerobic Zone 4 heart rate telemetry.
3. **3D Radar & Territory Conquest (8.0s – 12.5s):** Showcases GPS RTK precision, 3D topographic elevation curves, and territorial hex conquest across real-world athletic tracks.
4. **Photoreal 3D Stadium & Photo-Finish (12.5s – 17.5s):** Highlights 2000 FPS slit-scan video referee technology, World Athletics compliance, and official finish line wire splits.
5. **Personal Record & Autonomous Coach (17.5s – 22.0s):** Celebrates personal record milestones with an Olympic gold laurel explosion, 3D muscle load atlas heatmaps, and circadian recovery dials.
6. **Community Relays & Viral Share Cards (22.0s – 26.5s):** Demonstrates instant generation of 1080x1920 story share cards, QR deep-link telemetry verification, and club challenges.
7. **Sovereign CTA (26.5s – 30.0s):** Final monolithic device resolve, 100% Offline Vault trust seal, and high-impact App Store / Google Play call-to-action: **"Ignite Your Apex"**.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ 30.0s APP STORE PREVIEW VIDEO TIMELINE (1800 FRAMES @ 60 FPS)               │
├───────┬────────────┬─────────────────────────────┬──────────────────────────┤
│ Scene │ Timecode   │ Core Narrative Arc          │ Primary UI Screen Focus  │
├───────┼────────────┼─────────────────────────────┼──────────────────────────┤
│ 01    │ 00:00–03.5 │ Sovereign Ignition & Hook   │ Monolithic Emblem Reveal │
│ 02    │ 03.5–08.0  │ Live Biometrics & 1/1000s   │ ActivityRecordingScreen  │
│ 03    │ 08.0–12.5  │ 3D Radar Turf Conquest      │ MapScreen / TurfConquest │
│ 04    │ 12.5–17.5  │ 3D Stadium & 2000 FPS Gate  │ VideoReferee / 3D Track  │
│ 05    │ 17.5–22.0  │ Personal Best & Muscle Atlas│ PersonalBests / Recovery │
│ 06    │ 22.0–26.5  │ Social Relays & Share Cards │ SocialFeed / Share Cards │
│ 07    │ 26.5–30.0  │ Sovereign Call-to-Action    │ App Icon / Store Badges  │
└───────┴────────────┴─────────────────────────────┴──────────────────────────┘
```

---

## 2. Global Audio & Kinetic Motion Specifications

### 2.1 60 FPS Frame-Accurate Timing & Motion Tokens
All animation in the video strictly enforces the curves and durations established in [`MOTION_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/MOTION_KIT.md):
- **`AppCurves.emphasized` (`cubic-bezier(0.23, 1.0, 0.32, 1.0)`):** High-speed sprint burst followed by smooth, grounded settling. Used for UI screen reveals and metric tickers.
- **`AppCurves.springy` (`cubic-bezier(0.175, 0.885, 0.32, 1.2)`):** Taut mechanical snap for gold medals, laurel wreaths, and territory claimed badges.
- **`AppCurves.standard` (`cubic-bezier(0.215, 0.61, 0.355, 1.0)`):** Snappy transitions and Dynamic Island morphs.
- **60 FPS Master Cadence:** Every frame is exactly $16.667\text{ ms}$. Total frame count is strictly $1800\text{ frames}$.

### 2.2 Audio Design & Sound Effects (SFX) Track
The audio score follows an orchestral cyber-athletic crescendo:
- **00:00.00 – 00:03.50:** Sub-bass drop (40 Hz sweep), acoustic starter pistol echo, low synthetic heartbeat (60 BPM).
- **00:03.50 – 00:08.00:** Rhythmic heartbeat accelerates to 174 BPM, rapid high-frequency clicker as split timer counts up (`00:09.58`), biometric sonar pulse.
- **00:08.00 – 00:12.50:** Electronic radar sweep ping (cyan tone), tactile hexagonal latch sound as sector is claimed.
- **00:12.50 – 00:17.50:** Stadium crowd swell, starter gun crack (`0.118s`), high-velocity supersonic laser whoosh as the athlete crosses the 2000 FPS slit-scan line.
- **00:17.50 – 00:22.00:** Symphonic brass chord, golden chime for personal record celebration.
- **00:22.00 – 00:26.50:** Camera shutter sound (`HapticFeedback.mediumImpact`), paper-snap card generation sound.
- **00:26.50 – 00:30.00:** Sovereign bass resolve, resonant cymbal swell into clean athletic silence on final logo lockup.

---

## 3. Scene-by-Scene Storyboard Specification

### Scene 01: The Sovereign Hook & Brand Reveal (00:00.00 – 00:03.50)
- **Duration / Frames:** 3.50s (Frames 0 – 210).
- **Asset Keyframe:** [`brand/preview-video/scene1_hook_ignition.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/preview-video/scene1_hook_ignition.svg)
- **Visual Description:** Pitch-black obsidian void (`#030712`). At $0.2s$, concentric stadium radar rings ignite with subtle laser-cyan pulses. The colossal RunCyra monogram "R" expands with specular rim highlights, speed wings glowing at $18^\circ$ forward slant, and the 24K gold diamond apex flaring.
- **Camera Movement:** Slow camera pull-back with $1.08 \rightarrow 1.00$ scale over 180 frames (`AppCurves.emphasized`).
- **On-Screen Typography:**
  - **EN (Canonical):** `PRECISION OLYMPIC SPEED ENGINE // Sub-Millisecond GPS Timing & Photoreal 3D Biomechanics`
  - **CS (Subtitle):** `PŘESNÝ OLYMPIJSKÝ SYSTÉM // Sub-milisekundové měření sprintu a fotorealistická 3D biometrie`
- **Transition Out:** Dynamic camera push-in into monogram loop, morphing into the Dynamic Island HUD.

---

### Scene 02: Live Biometric Telemetry & 1/1000s HUD (00:03.50 – 00:08.00)
- **Duration / Frames:** 4.50s (Frames 210 – 480).
- **Asset Keyframe:** [`brand/preview-video/scene2_telemetry_hud.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/preview-video/scene2_telemetry_hud.svg)
- **Visual Description:** `ActivityRecordingScreen` in active 100m sprint mode. Dynamic Island expands from top into full Live Activity pill. Tabular monospace digits in `Barlow Condensed` rapidly tick up to `00:09.582`. The heart rate gauge pulses in vivid Crimson Zone 4 (`174 BPM`), velocity gauge clocks `11.64 M/S` (41.9 km/h), and cadence displays `264 SPM`. Ground contact oscilloscope pulse animates at bottom.
- **Camera Movement:** Static lock with subtle 3D parallax tilt responsive to mock sprinter footstrikes.
- **On-Screen Typography:**
  - **EN (Canonical):** `LIVE BIOMETRIC HUD // 1/1000s Splits, Dynamic Island & Stride Analysis`
  - **CS (Subtitle):** `ŽIVÝ BIOMETRICKÝ HUD // Měření na 1/1000s, Dynamic Island a rozbor biomechaniky kroku`
- **Transition Out:** Lateral telemetric wipe with $22^\circ$ isometric tilt into the 3D radar conquest map.

---

### Scene 03: 3D Radar Topography & Territory Conquest (00:08.00 – 00:12.50)
- **Duration / Frames:** 4.50s (Frames 480 – 750).
- **Asset Keyframe:** [`brand/preview-video/scene3_gps_conquest.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/preview-video/scene3_gps_conquest.svg)
- **Visual Description:** `MapScreen` & `TurfConquestScreen`. Dark isometric satellite track mesh with real-time GPS RTK route glowing in laser cyan. The user sprints across Sector 07 ("Emil Zátopek Arena"), triggering a luminous hexagonal claim shockwave. Territorial dominance meter surges to `84.2% CONTROL`, crowning the user `#1 Regional Champion`. Elevation profile animates below.
- **Camera Movement:** 3D orbital camera pan around the track curve from $45^\circ$ elevation angle down to $25^\circ$.
- **On-Screen Typography:**
  - **EN (Canonical):** `3D RADAR TOPOGRAPHY // Claim Stadium Sectors & Dominate Regional Segments`
  - **CS (Subtitle):** `3D RADAROVÁ TOPOGRAFIE // Dobývejte stadiony a ovládněte regionální segmenty`
- **Transition Out:** Rapid forward zoom through the center of Sector 07 directly onto the stadium track finish straightaway.

---

### Scene 04: Photoreal 3D Stadium & 2000 FPS Photo-Finish (00:12.50 – 00:17.50)
- **Duration / Frames:** 5.00s (Frames 750 – 1050).
- **Asset Keyframe:** [`brand/preview-video/scene4_stadium_photo_finish.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/preview-video/scene4_stadium_photo_finish.svg)
- **Visual Description:** Midnight Olympic stadium with floodlights blazing against dark skies. 8-lane tartan track surface. The user's runner silhouette lunges across the finish line wire. Instant slit-scan visualizer cuts in at 2000 FPS with vertical laser beam. World Athletics certified jury badge certifies `WIND: +1.4 M/S [LEGAL]` and `REACTION TIME: 0.118s`. Official split locks at `00:09.582`.
- **Camera Movement:** High-speed lateral tracking shot matching sprinter velocity, freezing on the finish wire slit-scan moment.
- **On-Screen Typography:**
  - **EN (Canonical):** `PHOTOREAL 3D STADIUM // 2000 FPS Slit-Scan Gate & World Athletics Video Referee`
  - **CS (Subtitle):** `FOTOREALISTICKÝ 3D STADION // Cílová kamera 2000 FPS a video rozhodčí World Athletics`
- **Transition Out:** High-energy white laser flash into personal best celebration.

---

### Scene 05: Personal Record & Autonomous Coach (00:17.50 – 00:22.00)
- **Duration / Frames:** 4.50s (Frames 1050 – 1320).
- **Asset Keyframe:** [`brand/preview-video/scene5_personal_best.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/preview-video/scene5_personal_best.svg)
- **Visual Description:** `PersonalBestsScreen` milestone celebration. Golden laurel wreath and Olympic champion medal burst onto the card (`AppCurves.springy`). Split delta pill explodes with `-0.48s ALL-TIME IMPROVEMENT`. Dual analytics cards reveal the 3D Muscle Load Atlas (Hamstring strain, Quadriceps drive) and Circadian Recovery Dial at `96% READY`. Autonomous Olympic Coach card delivers personalized biomechanical advice.
- **Camera Movement:** Frontal hero lock with subtle floating card bobbing ($4\text{ px}$ vertical sine float).
- **On-Screen Typography:**
  - **EN (Canonical):** `AUTONOMOUS COACH // Muscle Load Heatmaps, Circadian Recovery & Podium Celebrations`
  - **CS (Subtitle):** `AUTONOMNÍ TRENÉR // Atlas svalové zátěže, cirkadiánní regenerace a oslava rekordů`
- **Transition Out:** Cards fly outward laterally, revealing the social competition share card.

---

### Scene 06: Community Relays & Viral Share Cards (00:22.00 – 00:26.50)
- **Duration / Frames:** 4.50s (Frames 1320 – 1590).
- **Asset Keyframe:** [`brand/preview-video/scene6_social_relay.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/preview-video/scene6_social_relay.svg)
- **Visual Description:** `SocialFeedScreen` & `SocialShareController`. A 1080x1920 Story share card generates seamlessly with the slit-scan finish photo, verified split time, and cryptographic QR deep-link badge (`runcyra://share/rf-958`). Below, club relay challenge pills and native iOS Share Sheet buttons (Instagram Stories, TikTok) animate into place.
- **Camera Movement:** Dynamic 3D card tilt ($12^\circ$ yaw, $-8^\circ$ pitch) settling to face-on view over 60 frames.
- **On-Screen Typography:**
  - **EN (Canonical):** `COMMUNITY RELAYS // 1080x1920 Story Templates, Slit-Scan Gates & Verified QR Links`
  - **CS (Subtitle):** `TÝMOVÉ ŠTAFETY // Formáty pro Stories 1080x1920, cílové snímky a QR verifikace`
- **Transition Out:** Card shrinks smoothly into the center app icon on the final resolve.

---

### Scene 07: Sovereign Call-to-Action: Ignite Your Apex (00:26.50 – 00:30.00)
- **Duration / Frames:** 3.50s (Frames 1590 – 1800).
- **Asset Keyframe:** [`brand/preview-video/scene7_sovereign_cta.svg`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/preview-video/scene7_sovereign_cta.svg)
- **Visual Description:** Monolithic RunCyra App Icon with specular bevel and glowing cyan aura centers on the canvas. High-impact brand typography lockup: `RUNCYRA ATHLETICS`. Electric cyan CTA button pulses: `IGNITE YOUR APEX ➔`. Official Apple App Store and Google Play Store badges flank the bottom. 100% Offline Vault trust seal emphasizes sovereign local-first privacy.
- **Camera Movement:** Settling gently into final hero lock with ambient circular light expansion.
- **On-Screen Typography:**
  - **EN (Canonical):** `IGNITE YOUR APEX // Available Now on App Store & Google Play`
  - **CS (Subtitle):** `ZAŽEHNETE SVŮJ VRCHOL // Stáhněte si RunCyra na App Store a Google Play`
- **Final Frame (Frame 1800):** Clean hold on the logo, app icon, and store badges for zero-jank looping.

---

## 4. Bilingual On-Screen Copy Matrix & ARB Strings

All text elements displayed in the video correspond to canonical localization keys:

| Scene | ARB Key | English Canonical On-Screen Copy | Český překlad titulků (`app_cs.arb`) |
| :--- | :--- | :--- | :--- |
| **01** | `videoCaptionHook` | **PRECISION OLYMPIC SPEED ENGINE**<br>Sub-Millisecond GPS Timing & 3D Biomechanics | **PŘESNÝ OLYMPIJSKÝ SYSTÉM**<br>Sub-milisekundové měření a 3D biometrie |
| **02** | `videoCaptionTelemetry` | **LIVE BIOMETRIC HUD**<br>1/1000s Splits, Dynamic Island & Stride Analysis | **ŽIVÝ BIOMETRICKÝ HUD**<br>Měření na 1/1000s, Dynamic Island a rozbor kroku |
| **03** | `videoCaptionConquest` | **3D RADAR TOPOGRAPHY**<br>Claim Stadium Sectors & Dominate Segments | **3D RADAROVÁ TOPOGRAFIE**<br>Dobývejte stadiony a ovládněte segmenty |
| **04** | `videoCaptionPhotoFinish`| **PHOTOREAL 3D STADIUM**<br>2000 FPS Slit-Scan & Video Referee | **FOTOREALISTICKÝ 3D STADION**<br>Cílová kamera 2000 FPS a video rozhodčí |
| **05** | `videoCaptionCoach` | **AUTONOMOUS COACH**<br>Muscle Load Heatmaps & Podium Celebrations | **AUTONOMNÍ TRENÉR**<br>Atlas svalové zátěže a oslava osobních rekordů |
| **06** | `videoCaptionSocial` | **COMMUNITY RELAYS**<br>1080x1920 Story Templates & Verified QR Links | **TÝMOVÉ ŠTAFETY**<br>Stories 1080x1920, cílové snímky a QR verifikace |
| **07** | `videoCaptionCta` | **IGNITE YOUR APEX**<br>Available Now on App Store & Google Play | **ZAŽEHNETE SVŮJ VRCHOL**<br>Stáhněte si RunCyra na App Store a Google Play |

---

## 5. Technical Store Export & Compliance Checklist

### 5.1 Apple App Store Preview Video Guidelines (App Store Connect)
- [ ] **Exact Duration Window:** Strictly between 15.00s and 30.00s. RunCyra master is locked at **exactly 30.00s (1800 frames)**.
- [ ] **Target Device Resolutions:**
  - [ ] **6.7" iPhone (16 Pro Max / 15 Pro Max):** $1290\times 2796\text{ px}$ (or $1080\times 1920\text{ px}$ proportional fallback).
  - [ ] **6.5" iPhone (14 Plus / 11 Pro Max):** $1080\times 1920\text{ px}$ or $886\times 1920\text{ px}$.
  - [ ] **12.9" iPad Pro:** $2048\times 2732\text{ px}$ or $1200\times 1600\text{ px}$.
- [ ] **Video Codec & Container:**
  - [ ] **Master Export:** Apple ProRes 422 HQ `.mov` (lossless archive).
  - [ ] **Store Binary:** H.264 or HEVC (H.265) `.mp4` / `.m4v`, Main / High Profile, Level 4.2+.
- [ ] **Frame Rate:** Strictly **60.00 FPS** (or 30.00 FPS). Never use 24, 25, or 29.97 FPS.
- [ ] **Audio Bitrate & Sample Rate:** Stereo AAC, 48 kHz, 256–320 kbps. **No copyrighted music**.
- [ ] **Strict Content Rules (Guideline 2.3.3):**
  - [ ] Video shows **real in-app user interface**, interactions, and telemetry.
  - [ ] No footage of real-world humans running outside the device simulation frame.
  - [ ] No mentions of device pricing, discounts, or competitor platforms (e.g. Android/Google Play mentions must be omitted in the iOS App Store preview cut).

### 5.2 Google Play Store Promo Video Guidelines
- [ ] **Video Container:** Hosted on YouTube (URL entered in Google Play Console).
- [ ] **Formats Supported:**
  - [ ] **Landscape Master:** 16:9 ($1920\times 1080\text{ px}$).
  - [ ] **Shorts / Portrait Cut:** 9:16 ($1080\times 1920\text{ px}$).
- [ ] **Monetization & Copyright:** YouTube video must have monetization turned **OFF**, zero Content ID claims, and privacy set to Public or Unlisted.
- [ ] **Clean Title & Thumbnail:** Thumbnail uses high-contrast Scene 01 or Scene 04 visual without play buttons pre-baked.

---

## 6. Production FFmpeg Encoding Commands

To generate store-compliant MP4 deliveries from rendered ProRes image sequences:

```bash
# 1. Apple App Store Master (H.264, 1080x1920, 60 FPS, Stereo AAC 48kHz, strictly 30.00s)
ffmpeg -y -r 60 -i render/frame_%04d.png -i audio/master_mix_stereo.wav \
  -c:v libx264 -profile:v high -level 4.2 -pix_fmt yuv420p -crf 18 \
  -c:a aac -b:a 256k -ar 48000 \
  -t 30.00 \
  export/runcyra_app_store_preview_1080x1920_60fps.mp4

# 2. Apple App Store High-End HEVC (iPhone 16 Pro Max 1290x2796)
ffmpeg -y -r 60 -i render_4k/frame_%04d.png -i audio/master_mix_stereo.wav \
  -c:v libx265 -tag:v hvc1 -pix_fmt yuv420p -crf 19 \
  -c:a aac -b:a 320k -ar 48000 \
  -t 30.00 \
  export/runcyra_app_store_preview_1290x2796_hevc.mp4

# 3. Google Play Store / YouTube Shorts (9:16 1080x1920, 60 FPS)
ffmpeg -y -r 60 -i render/frame_%04d.png -i audio/master_mix_stereo.wav \
  -c:v libx264 -pix_fmt yuv420p -b:v 14M -maxrate 16M -bufsize 20M \
  -c:a aac -b:a 320k -ar 48000 \
  -t 30.00 \
  export/runcyra_google_play_promo_shorts_1080x1920.mp4
```

---

## 7. Asset Inventory & Keyframe Manifest

All master vector storyboard keyframes are authored in SVG at $1080\times 1920\text{ px}$ and mirrored across canonical brand paths:

```
design-system/runcyra-athletics/brand/preview-video/
├── scene1_hook_ignition.svg          [00:00–03.5s: Sovereign Monogram & Velocity Glow]
├── scene2_telemetry_hud.svg          [03.5–08.0s: Dynamic Island & 1/1000s Sprint Split]
├── scene3_gps_conquest.svg           [08.0–12.5s: 3D Radar Mesh & Territory Claimed]
├── scene4_stadium_photo_finish.svg   [12.5–17.5s: 3D Stadium & 2000 FPS Slit-Scan Gate]
├── scene5_personal_best.svg          [17.5–22.0s: Gold Laurels, Muscle Atlas & Coach]
├── scene6_social_relay.svg           [22.0–26.5s: 1080x1920 Story Cards & Relay Duels]
└── scene7_sovereign_cta.svg          [26.5–30.0s: App Icon, Store Badges & Privacy Seal]
```

*(Canonical assets stored in `design-system/runcyra-athletics/brand/preview-video/`.)*
