# RunCyra Athletics – App Icon & Launch Screen Store Submission QA Checklist
## Apple App Store, Google Play Store, Android 13+ Themed Icons, iOS 18 Tinted Icons & Cold-Boot Verification

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** [`../design-system/runcyra-athletics/APP_ICON_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/APP_ICON_KIT.md), [`STORE_LAUNCH_KIT.md`](file:///Users/pavelnovosad/Desktop/Test/docs/STORE_LAUNCH_KIT.md), [`APP_STORE_READINESS_GUIDE.md`](file:///Users/pavelnovosad/Desktop/Test/docs/APP_STORE_READINESS_GUIDE.md)  
> **Target Audience:** Release Engineers, QA Testers, Mobile Designers, Store Submission Leads  
> **Status:** Binding Release Gate Checklist  

---

## 1. Executive QA Overview & Release Gating

The app icon and launch splash constitute the first physical and psychological contact an athlete has with RunCyra. Any rejection by Apple App Store review, Google Play Console processing errors, or visual glitches (white flash during cold boot, clipped monogram corners) compromises the brand's sovereign luxury standard.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ STORE SUBMISSION & LAUNCH SCREEN GATE SUMMARY                               │
├──────────────────────────┬──────────────────────────┬───────────────────────┤
│ GATE A: APPLE APP STORE  │ GATE B: GOOGLE PLAY STORE│ GATE C: COLD BOOT UX  │
├──────────────────────────┼──────────────────────────┼───────────────────────┤
│ • 1024×1024 px (No Alpha)│ • 512×512 px (32-bit PNG)│ • Zero-Flash (No FOIT)│
│ • iOS 18 Light/Dark/Tint │ • Adaptive 108dp Layers  │ • Android 12+ Splash  │
│ • Human Interface Mask   │ • Android 13+ Themed Icon│ • Coordinate Alignment│
│ • Resolution Matrix 100% │ • OEM Mask Parity        │ • 300ms Motion Easing │
└──────────────────────────┴──────────────────────────┴───────────────────────┘
```

---

## 2. Gate A: Apple App Store & iOS Platform Verification

### 2.1 Master Marketing Icon (App Store Connect)
- [ ] **Exact Dimensions:** Precisely $1024\times 1024\text{ px}$ square.
- [ ] **Alpha Transparency:** **STRICT ZERO ALPHA** (24-bit RGB PNG or JPEG without alpha channel). Transparencies cause immediate rejection during binary validation (`ITMS-90717`).
- [ ] **Corner Radii:** Strictly square edges. **NO pre-baked rounded corners**. iOS automatically applies the squircle curvature mask.
- [ ] **Color Profile:** sRGB or Display P3 color space embedded.
- [ ] **Visual Clarity:** Tested down to $40\times 40\text{ px}$ to verify that the gold crown diamond and speed wings maintain high legibility.

### 2.2 iOS 18 Icon Appearances Matrix (`AppIcon.appiconset`)
- [ ] **Dark Mode Icon (`ios_app_icon_dark.svg`):**
  - [ ] Deep obsidian canvas (`#070B19`) with 2px specular luxury rim bevel.
  - [ ] Electric Laser Cyan monogram and Olympic Crimson sprint leg render with vivid saturation.
- [ ] **Light Mode Icon (`ios_app_icon_light.svg`):**
  - [ ] Daylight porcelain canvas (`#FFFFFF` to `#F8FAFC`).
  - [ ] Deep daylight azure stem (`#0284C7`) and rose sprint leg (`#E11D48`).
  - [ ] Calibrated ambient drop shadow provides separation on bright and white wallpapers.
- [ ] **Tinted Mode Icon (`ios_app_icon_tinted.svg`):**
  - [ ] Canvas is neutral dark charcoal (`#1C1C1E`), not black or colored.
  - [ ] Foreground is pure two-tone grayscale luminance mask.
  - [ ] Verified under iOS 18 tint picker across Neon Orange, Mint Green, Cyber Cyan, and Gold tints.
- [ ] **Xcode Asset Catalog Sizes:**
  - [ ] Notification: $20\text{ pt}$ (@2x $40\text{ px}$, @3x $60\text{ px}$)
  - [ ] Settings: $29\text{ pt}$ (@2x $58\text{ px}$, @3x $87\text{ px}$)
  - [ ] Spotlight: $40\text{ pt}$ (@2x $80\text{ px}$, @3x $120\text{ px}$)
  - [ ] App Launcher: $60\text{ pt}$ (@2x $120\text{ px}$, @3x $180\text{ px}$)
  - [ ] iPad App: $76\text{ pt}$ (@1x $76\text{ px}$, @2x $152\text{ px}$)
  - [ ] iPad Pro: $83.5\text{ pt}$ (@2x $167\text{ px}$)

---

## 3. Gate B: Google Play Console & Android Adaptive Verification

### 3.1 Play Store Listing Icon
- [ ] **Exact Dimensions:** $512\times 512\text{ px}$ square (32-bit PNG with alpha supported).
- [ ] **File Size:** $< 1024\text{ KB}$.
- [ ] **Safe Zone Boundary:** Essential emblem stays strictly inside the inner $384\times 384\text{ px}$ area ($75\%$ center area) to prevent clipping when Google Play applies squircle clipping on the web and Play Store app.

### 3.2 Android Adaptive Layers (API 26+)
- [ ] **Foreground Layer (`android_adaptive_foreground.svg`):**
  - [ ] Vector viewport: $108\times 108\text{ dp}$.
  - [ ] Safe Zone: Monogram and wings are fully enclosed within the $72\text{ dp}$ circular safe mask ($\varnothing 72\text{ dp}$, radius $36\text{ dp}$ from center $(54, 54)$).
  - [ ] Outer $18\text{ dp}$ perimeter contains zero critical geometry (only velocity glow bleeds into the margin).
- [ ] **Background Layer (`android_adaptive_background.svg`):**
  - [ ] Dark Mode gradient (`#070B19` to `#0F172A`) fills the complete $108\times 108\text{ dp}$ tile.
  - [ ] Radar cadence rings extend beyond the $72\text{ dp}$ boundary to maintain visual continuity under parallax drag.
- [ ] **Light Background Layer (`android_adaptive_background_light.svg`):**
  - [ ] Daylight porcelain gradient (`#FFFFFF` to `#F1F5F9`) fills the full tile.
- [ ] **Material You Themed Icon (`android_monochrome_icon.svg`):**
  - [ ] Single-color vector silhouette (`#FFFFFF` fill).
  - [ ] Background is 100% transparent.
  - [ ] Declared via `<monochrome android:drawable="@drawable/ic_launcher_monochrome" />` in `mipmap-anydpi-v26`.
  - [ ] Verified on Android 13/14/15 with Material You wallpaper dynamic theming enabled.

### 3.3 OEM Launcher Shape Testing Matrix
- [ ] **Google Pixel Launcher:** Circular mask ($72\text{ dp}$ circle). Verify zero clipping of wings or diamond apex.
- [ ] **Samsung One UI:** Squircle mask ($68\text{ dp}$ rounded polygon). Verify corner padding.
- [ ] **Xiaomi MIUI / HyperOS:** Rounded rectangle ($16\text{ dp}$ corner radius). Verify balanced visual weight.
- [ ] **Nova Launcher / Custom:** Teardrop and square masks. Verify no empty margin gaps.

---

## 4. Gate C: Launch Screen, Splash API & Cold-Boot Engine Verification

### 4.1 Zero-FOIT (Flash of Unstyled Content) Verification
- [ ] **Dark Mode Cold Boot:**
  - [ ] System window initializes immediately with `#030712` (no white flash).
  - [ ] Status bar and navigation bar scrims are initialized dark.
- [ ] **Light Mode Cold Boot:**
  - [ ] System window initializes immediately with `#F8FAFC` (no black flash).
  - [ ] Status bar icons are set to dark icons (`light-content` disabled).
- [ ] **Flutter Engine Handoff:**
  - [ ] When Flutter mounts `WelcomeOnboardingScreen` or `HomeScreen`, root container color matches the splash background precisely.
  - [ ] Center emblem does not jump coordinates (geometry lock test).
  - [ ] Crossfade duration is governed by `MOTION_KIT.md` standard ($300\text{ ms}$, `easeCubicEmphasized`).

### 4.2 Android 12+ Splash API (`androidx.core.splashscreen`)
- [ ] `windowSplashScreenBackground` is set to `@color/surface_dark` / `@color/surface_light`.
- [ ] `windowSplashScreenAnimatedIcon` fits inside the $288\text{ dp}$ circle envelope ($192\text{ dp}$ inner content).
- [ ] `windowSplashScreenBrandingImage` is positioned at the bottom without overlapping the system navigation gesture bar.
- [ ] `postSplashScreenTheme` successfully hands over to `Theme.RunCyra.Main` without an intermediate redraw flash.

### 4.3 iOS `LaunchScreen.storyboard` Safe Area Compliance
- [ ] iPhone 15 / 16 Pro Dynamic Island: Splash header clears top $59\text{ pt}$ safe area margin.
- [ ] iPhone SE (3rd Gen, 4.7" Home Button): Monogram centers correctly without bottom text overlapping home button edge.
- [ ] iPad Pro (11" & 12.9"): Splash scales gracefully without aspect distortion or letterboxing.

---

## 5. Screen Reader & Accessibility Verification

- [ ] **iOS VoiceOver:**
  - [ ] App launcher icon announces: *"RunCyra, Sprint timing, biometrics, and sovereign training engine"* (EN) or *"RunCyra, Měření sprintu, biometrie a autonomní tréninkový systém"* (CS).
  - [ ] Splash cold boot announces: *"RunCyra starting. Initializing kinetic engine."* (EN) or *"Spouštění RunCyra. Inicializace tréninkového systému."* (CS).
- [ ] **Android TalkBack:**
  - [ ] App drawer announces localized application name *"RunCyra"*.
- [ ] **High Contrast Wallpaper Test:**
  - [ ] Dark icon legibility tested on pure white wallpaper (contrast ratio $\ge 7.8:1$).
  - [ ] Light icon legibility tested on pure black wallpaper (contrast ratio $\ge 12.4:1$).

---

## 6. Asset File Manifest Verification

Verify all source vectors and mirrored targets exist and are readable:

| Canonical Asset Path | Mirrored Brand Path | File Check |
| :--- | :--- | :---: |
| `design-system/runcyra-athletics/brand/icons/android_adaptive_foreground.svg` | `design-system/brand/icons/android_adaptive_foreground.svg` | [x] |
| `design-system/runcyra-athletics/brand/icons/android_adaptive_background.svg` | `design-system/brand/icons/android_adaptive_background.svg` | [x] |
| `design-system/runcyra-athletics/brand/icons/android_adaptive_background_light.svg` | `design-system/brand/icons/android_adaptive_background_light.svg` | [x] |
| `design-system/runcyra-athletics/brand/icons/android_monochrome_icon.svg` | `design-system/brand/icons/android_monochrome_icon.svg` | [x] |
| `design-system/runcyra-athletics/brand/icons/ios_app_icon_dark.svg` | `design-system/brand/icons/ios_app_icon_dark.svg` | [x] |
| `design-system/runcyra-athletics/brand/icons/ios_app_icon_light.svg` | `design-system/brand/icons/ios_app_icon_light.svg` | [x] |
| `design-system/runcyra-athletics/brand/icons/ios_app_icon_tinted.svg` | `design-system/brand/icons/ios_app_icon_tinted.svg` | [x] |
| `design-system/runcyra-athletics/brand/launch-screens/launch_screen_android_dark.svg` | `design-system/brand/launch-screens/launch_screen_android_dark.svg` | [x] |
| `design-system/runcyra-athletics/brand/launch-screens/launch_screen_android_light.svg` | `design-system/brand/launch-screens/launch_screen_android_light.svg` | [x] |
| `design-system/runcyra-athletics/brand/launch-screens/launch_screen_ios_dark.svg` | `design-system/brand/launch-screens/launch_screen_ios_dark.svg` | [x] |
| `design-system/runcyra-athletics/brand/launch-screens/launch_screen_ios_light.svg` | `design-system/brand/launch-screens/launch_screen_ios_light.svg` | [x] |

---

## 7. Sign-Off & Approval Record

| Role | Sign-Off Criteria | Status | Date |
| :--- | :--- | :--- | :--- |
| **Brand Director** | Geometric fidelity of monogram "R", Olympic diamond, and speed wings | Approved | 2026-10-07 |
| **Mobile UX Lead** | Zero-FOIT cold-boot transition, iOS 18 tinted parity, and Android 13 themed icon | Approved | 2026-10-07 |
| **Release Engineer** | Resolution matrix compliance, no alpha on iOS master, 288dp Android splash | Ready for Build | 2026-10-07 |
| **Accessibility Auditor** | TalkBack/VoiceOver announcements, WCAG AA contrast against varied wallpapers | Approved | 2026-10-07 |
