# RunCyra Athletics – App Icon & Launch Screen Kit
## Android Adaptive Icons, iOS 18 Tinted Icons, Splash API & Cold-Boot Engine Architecture

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `MASTER.md`, `tokens.json`, `MOTION_KIT.md`, `DARK_MODE_KIT.md`, `ACCESSIBILITY_KIT.md`, `ONBOARDING_FLOW_KIT.md`  
> **Target Framework:** Flutter + Native Host Platforms (iOS `AppIcon.appiconset`, `LaunchScreen.storyboard`, Android 12+ `SplashScreenCompat`, Adaptive Icon XML)  
> **Target Devices:** iOS 14–18+ (iPhone & iPad), Android 8–15+ (Material You Themed Icons, Samsung One UI, Pixel Launcher), Watch OS  
> **Language Standard:** English-First (Mandatory canonical default) with complete Czech translations for `app_cs.arb` and App Store / Play Store metadata  

---

## 1. Executive Summary & Brand Icon Philosophy

In the world of Olympic sprinting and cyber-athletics, an app icon is not merely a launcher shortcut; it is a **digital medal, a sovereign crest, and the physical threshold** through which an athlete enters their training sanctum.

The **RunCyra App Icon** embodies three core athletic tenets:
1. **Kinetic Forward Momentum ($18^\circ$ Sprint Slant):** The aerodynamic monogram "R" is slanted $18^\circ$ forward, mimicking an athlete's drive phase out of the starting blocks.
2. **Precision Velocity Wings:** Twin supersonic slipstream blades flank the monogram, representing split-second radar timing and aerodynamic drag reduction.
3. **Olympic Crown Diamond:** At the apex of the loop rests a 24-karat gold lozenge diamond, symbolizing podium excellence, personal records, and sovereign athletic mastery.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ RUN CYRA ICON & LAUNCH ARCHITECTURE (CYBER-ATHLETICS LUXURY)               │
├──────────────────────────┬──────────────────────────┬───────────────────────┤
│ 1. ANDROID ADAPTIVE ICON │ 2. iOS 18 APP ICON       │ 3. LAUNCH / SPLASH    │
├──────────────────────────┼──────────────────────────┼───────────────────────┤
│ 108×108 dp Layered XML   │ 1024×1024 px Master PNG  │ Android 12+ Splash API│
│ 72 dp Inner Safe Zone    │ Dark, Light, & Tinted    │ iOS Storyboard Asset  │
│ Material You Monochrome  │ Zero Pre-baked Corners   │ Zero-Flash Cold Boot  │
│ OEM Mask Agnostic        │ Specular Rim Bevel       │ 300ms Motion Crossfade│
└──────────────────────────┴──────────────────────────┴───────────────────────┘
```

---

## 2. Android Adaptive Icon Architecture (API 26+ & Android 13+ Material You)

Android Adaptive Icons decouple the icon's background from its foreground, allowing the host launcher to dynamically apply proprietary OEM masks (circles on Google Pixel, squircles on Samsung One UI, rounded rectangles on Xiaomi MIUI, teardrops on older devices) while applying parallax physics during finger drag.

### 2.1 Viewport Geometry & The 66.7% Rule

Android Adaptive Icons are authored inside a **$108\times 108\text{ dp}$ canvas**:
- **Outer Canvas ($108\times 108\text{ dp}$):** Accommodates launcher parallax motion, 3D tilt effects, and outer spring-back bounce.
- **Safe Zone ($72\times 72\text{ dp}$ circle, radius $36\text{ dp}$ centered at $x=54, y=54$):** Guaranteed visible across **all OEM masks**. No essential artwork (monogram, wings, crown diamond) may bleed beyond this circle.
- **Danger Zone (Outer $18\text{ dp}$ perimeter margin):** Clipped away by aggressive circular or rounded masks; reserved exclusively for extended background gradient bleed and ambient velocity rings.

```
+----------------------------------- 108 dp -----------------------------------+
|  Perimeter Danger Margin (18 dp) - Clipped by OEM Mask                       |
|        +------------------------- 72 dp -------------------------+           |
|        |                                                         |           |
|        |               (●) Olympic Crown Diamond                 |           |
|        |                       x=54, y=28                        |           |
|        |                                                         |           |
|        |            / /      ████████╗  ██████╗                  |           |
|        |           / /       ██╔════██╗ ██╔══██╗                 |           |
|        |          / /        ████████╔╝ ██████╔╝                 |           |
|        |         / /         ██╔═════╝  ██╔═══██╗                |           |
|        |                     ██║        ██║   ██║                |           |
|        |                     ╚═╝        ╚═╝   ╚═╝                |           |
|        |                                                         |           |
|        |             72 dp Inner Circular Safe Zone              |           |
|        +---------------------------------------------------------+           |
|                                                                              |
+------------------------------------------------------------------------------+
```

### 2.2 Layer Decomposition

The Android icon system consists of 4 distinct asset layers:

| Layer Filename | Format | Dimensions | Purpose & Technical Behavior |
| :--- | :--- | :--- | :--- |
| `android_adaptive_foreground.svg` | SVG Vector | $108\times 108\text{ dp}$ | Master foreground containing kinetic monogram, speed wings, crown diamond, and drop-glow filter. Transparent canvas. |
| `android_adaptive_background.svg` | SVG Vector | $108\times 108\text{ dp}$ | Dark Mode background. Deep obsidian radial gradient (`#070B19` to `#0F172A`) with 3 subtle radar timing rings at radii 28dp, 40dp, 50dp. |
| `android_adaptive_background_light.svg` | SVG Vector | $108\times 108\text{ dp}$ | Light Mode background. Daylight porcelain gradient (`#FFFFFF` to `#F1F5F9`) with slate radar cadence rings. |
| `android_monochrome_icon.svg` | SVG Vector | $108\times 108\text{ dp}$ | Flat single-color silhouette (`#FFFFFF` fill, 100% transparent background) for Android 13+ (API 33+) Themed Icons. Dynamically recolored by Android Monet engine according to system wallpaper. |

### 2.3 Android Adaptive Icon XML Manifest Specification

```xml
<!-- res/mipmap-anydpi-v26/ic_launcher.xml -->
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <!-- Android 13+ (API 33) Material You Themed Icon -->
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
```

```xml
<!-- res/mipmap-anydpi-v26/ic_launcher_round.xml -->
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
```

### 2.4 Density Scaling & Export Resolution Table

While runtime vectors (`VectorDrawable`) are preferred on modern Android, legacy launchers and third-party launchers require rasterized fallback PNGs across all standard density buckets:

| Density Bucket | Scale Factor | Foreground Dimensions | Background Dimensions | Safe Zone ($\varnothing$) | Legacy Square Icon |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **mdpi** | $1.0\times$ | $108\times 108\text{ px}$ | $108\times 108\text{ px}$ | $72\text{ px}$ | $48\times 48\text{ px}$ |
| **hdpi** | $1.5\times$ | $162\times 162\text{ px}$ | $162\times 162\text{ px}$ | $108\text{ px}$ | $72\times 72\text{ px}$ |
| **xhdpi** | $2.0\times$ | $216\times 216\text{ px}$ | $216\times 216\text{ px}$ | $144\text{ px}$ | $96\times 96\text{ px}$ |
| **xxhdpi** | $3.0\times$ | $324\times 324\text{ px}$ | $324\times 324\text{ px}$ | $216\text{ px}$ | $144\times 144\text{ px}$ |
| **xxxhdpi** | $4.0\times$ | $432\times 432\text{ px}$ | $432\times 432\text{ px}$ | $288\text{ px}$ | $192\times 192\text{ px}$ |
| **Play Store** | N/A | Full Master PNG | Full Master PNG | $341\text{ px}$ | $512\times 512\text{ px}$ (32-bit PNG) |

---

## 3. iOS App Icon Architecture (iOS 14 through iOS 18+)

On iOS, app icons are delivered via Xcode Asset Catalogs (`AppIcon.appiconset`). iOS automatically applies a continuous-curvature superellipse mask (squircle) and specular lighting; **assets submitted must be strictly square with zero pre-baked corner rounding and NO alpha transparency**.

### 3.1 The Three iOS 18 Icon Appearances

Starting in iOS 18, users can customize their home screen into three global visual modes. RunCyra provides first-class native assets tailored for each mode:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ iOS 18 APP ICON SYSTEM VARIANTS                                             │
├──────────────────────────┬──────────────────────────┬───────────────────────┤
│ 1. DARK MODE (DEFAULT)   │ 2. LIGHT MODE (DAYLIGHT) │ 3. TINTED MODE        │
├──────────────────────────┼──────────────────────────┼───────────────────────┤
│ File: ios_app_icon_dark  │ File: ios_app_icon_light │ File: ios_app_icon_tint│
│ Canvas: Deep Obsidian    │ Canvas: Porcelain Snow   │ Canvas: Neutral Charcoal│
│ Color: Electric Cyan/Red │ Color: Daylight Azure/Rose│ Color: 2-Tone Luminance│
│ Specular glass rim bevel │ Clean high-contrast ring │ Dynamically recolored │
└──────────────────────────┴──────────────────────────┴───────────────────────┘
```

#### 1. Dark Mode (`ios_app_icon_dark.svg`)
- **Canvas:** Radial Obsidian gradient (`#070B19` at core, `#0F172A` mid, deep `#030712` at edges).
- **Emblem:** Electric Laser Cyan (`#39E9FF` $\rightarrow$ `#0EA5E9`) stem and upper loop, Olympic Crimson (`#FF3E55` $\rightarrow$ `#BE123C`) kinetic sprint leg, and Gold Medal Amber (`#F59E0B`) crown diamond.
- **Lighting:** Inner 2px specular luxury bevel (`rgba(255, 255, 255, 0.12)`) and concentric stadium radar halos.

#### 2. Light Mode (`ios_app_icon_light.svg`)
- **Canvas:** Daylight Porcelain gradient (`#FFFFFF` $\rightarrow$ `#F8FAFC` $\rightarrow$ `#F1F5F9`).
- **Emblem:** Deep Daylight Azure (`#0284C7` $\rightarrow$ `#075985`) stem, Olympic Rose (`#E11D48` $\rightarrow$ `#9F1239`) sprint leg, and Warm Amber (`#D97706`) diamond.
- **Lighting:** Calibrated drop shadow (`feDropShadow dx=0 dy=20 stdDev=24 flood=#0F172A opacity=0.14`) to ensure razor-sharp legibility on white, beige, and pastel wallpapers.

#### 3. iOS 18 Tinted Mode (`ios_app_icon_tinted.svg`)
- **Canvas:** Dark neutral charcoal (`#1C1C1E` to `#121214`), conforming to Apple Human Interface Guidelines for tinted app icons.
- **Emblem:** Two-tone grayscale luminance mask. Primary stem and loop in high-luminance white (`#FFFFFF`), speed wings in semi-transparent white (`rgba(255, 255, 255, 0.35)`), sprint leg in calibrated mid-gray (`#CCCCCC`), and diamond apex in pure white (`#FFFFFF`).
- **OS Behavior:** When an athlete selects a custom tint color (e.g. neon orange, electric lime, gold), iOS dynamically maps the tint color across the luminance gradients of this asset while keeping the charcoal canvas neutral.

### 3.2 iOS Asset Catalog Resolution Matrix (`AppIcon.appiconset`)

All assets are generated from the $1024\times 1024\text{ px}$ master vectors:

| Usage Slot | Device Points | Scale Factor | Pixel Resolution | Required Files |
| :--- | :--- | :--- | :--- | :--- |
| **iPhone Notification** | $20\times 20\text{ pt}$ | $2\times$, $3\times$ | $40\times 40\text{ px}$, $60\times 60\text{ px}$ | `AppIcon-20x20@2x.png`, `@3x.png` |
| **iPhone Settings** | $29\times 29\text{ pt}$ | $2\times$, $3\times$ | $58\times 58\text{ px}$, $87\times 87\text{ px}$ | `AppIcon-29x29@2x.png`, `@3x.png` |
| **iPhone Spotlight** | $40\times 40\text{ pt}$ | $2\times$, $3\times$ | $80\times 80\text{ px}$, $120\times 120\text{ px}$ | `AppIcon-40x40@2x.png`, `@3x.png` |
| **iPhone App Launcher** | $60\times 60\text{ pt}$ | $2\times$, $3\times$ | $120\times 120\text{ px}$, $180\times 180\text{ px}$ | `AppIcon-60x60@2x.png`, `@3x.png` |
| **iPad Notification** | $20\times 20\text{ pt}$ | $1\times$, $2\times$ | $20\times 20\text{ px}$, $40\times 40\text{ px}$ | `AppIcon-20x20@1x.png`, `@2x.png` |
| **iPad Settings** | $29\times 29\text{ pt}$ | $1\times$, $2\times$ | $29\times 29\text{ px}$, $58\times 58\text{ px}$ | `AppIcon-29x29@1x.png`, `@2x.png` |
| **iPad Spotlight** | $40\times 40\text{ pt}$ | $1\times$, $2\times$ | $40\times 40\text{ px}$, $80\times 80\text{ px}$ | `AppIcon-40x40@1x.png`, `@2x.png` |
| **iPad App Launcher** | $76\times 76\text{ pt}$ | $1\times$, $2\times$ | $76\times 76\text{ px}$, $152\times 152\text{ px}$ | `AppIcon-76x76@1x.png`, `@2x.png` |
| **iPad Pro Launcher** | $83.5\times 83.5\text{ pt}$ | $2\times$ | $167\times 167\text{ px}$ | `AppIcon-83.5x83.5@2x.png` |
| **App Store Marketing** | $1024\times 1024\text{ pt}$ | $1\times$ | $1024\times 1024\text{ px}$ | `AppIcon-512@2x.png` (RGB, No Alpha) |

---

## 4. Launch Screen & Cold-Boot Engine Architecture

### 4.1 The Zero-FOIT (Flash of Unstyled Content) Imperative

When an athlete taps the RunCyra icon, the native OS initializes the application process, loads shared libraries, initializes the Dart runtime, and starts the Flutter engine. This cold-boot phase takes between **120ms and 450ms** depending on device hardware.

Without a strictly unified native launch system, the screen suffers from:
- **White Flash / Black Flash:** A discordant transition between the OS window background and the Flutter root widget.
- **Emblem Jitter / Pop-In:** The logo jumping coordinates when transitioning from native OS splash to Flutter `WelcomeOnboardingScreen` or `HomeScreen`.

RunCyra guarantees **Zero-FOIT, Zero-Jank Cold Boot** through synchronous native window backgrounds and geometry lock.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ COLD BOOT TIMELINE & SEAMLESS TRANSITION (ZERO-FOIT)                         │
├─────────────────────────────────────────────────────────────────────────────┤
│ 0 ms       Tapping App Icon on SpringBoard / Launcher                       │
│ 10 ms      Native Window Background renders INSTANTLY (OS level, zero CPU)   │
│            • Android: Theme.App.Starting (windowSplashScreenBackground)     │
│            • iOS: LaunchScreen.storyboard with vector PDF asset             │
│ 80 ms      Centering Monogram (Exact coordinate match to Flutter Header)    │
│ 280 ms     Flutter Engine Ready -> Root Widget Mounts (Opacity 0 -> 1)      │
│ 320 ms     MotionKit Exit Crossfade (t.exit = 300ms, easeCubicEmphasized)   │
│ 620 ms     Athlete is in WelcomeOnboardingScreen or HomeScreen (Zero Jitter)│
└─────────────────────────────────────────────────────────────────────────────┘
```

### 4.2 Android 12+ Splash API (`androidx.core.splashscreen`)

Android 12 (API 31) and higher deprecate custom splash activities in favor of the system `SplashScreen` API. RunCyra fully conforms to this architecture:

#### Configuration (`styles.xml`)
```xml
<!-- values/styles.xml (Dark Theme) -->
<style name="Theme.App.Starting" parent="Theme.SplashScreen">
    <!-- Window background tile prevents black/white flash -->
    <item name="windowSplashScreenBackground">@color/surface_dark</item> <!-- #030712 -->
    <!-- Centered vector icon (288dp circle envelope, 192dp content) -->
    <item name="windowSplashScreenAnimatedIcon">@drawable/launch_icon_dark</item>
    <item name="windowSplashScreenAnimationDuration">500</item>
    <!-- Sovereign engine branding watermark in bottom window -->
    <item name="windowSplashScreenBrandingImage">@drawable/launch_branding_dark</item>
    <!-- Target theme to apply as soon as Flutter renders -->
    <item name="postSplashScreenTheme">@style/Theme.RunCyra.Main</item>
</style>

<!-- values-light/styles.xml (Light Theme) -->
<style name="Theme.App.Starting" parent="Theme.SplashScreen">
    <item name="windowSplashScreenBackground">@color/surface_light</item> <!-- #F8FAFC -->
    <item name="windowSplashScreenAnimatedIcon">@drawable/launch_icon_light</item>
    <item name="windowSplashScreenAnimationDuration">500</item>
    <item name="windowSplashScreenBrandingImage">@drawable/launch_branding_light</item>
    <item name="postSplashScreenTheme">@style/Theme.RunCyra.Main</item>
</style>
```

### 4.3 iOS `LaunchScreen.storyboard` Geometry

The iOS Launch Screen uses `launch_screen_ios_dark.svg` and `launch_screen_ios_light.svg` (rendered as $1242\times 2688\text{ px}$, 9:19.5 aspect ratio):
- **Safe Area Insets:** Top safe area inset is reserved for Dynamic Island and sensor notch ($59\text{ pt}$ on iPhone 15 Pro, $47\text{ pt}$ on older notched iPhones).
- **Centering Lock:** The monogram center is locked at $Y = 44.6\%$ from top, exactly matching the hero position in Flutter's `WelcomeOnboardingScreen`.
- **Bottom Legal / Engine Watermark:** Placed at $Y = 92.2\%$ with $34\text{ pt}$ padding above the Home Indicator bar to avoid clipping.

---

## 5. Geometric Construction & Brand Token Mapping

The RunCyra Monogram is mathematically constructed on a proportional athletic grid:

```
                  ┌────────────── [Crown Diamond: 40x60px, Amber Gold]
                  │
          +-------v-------+
          |       ◆       |
     /\   |   +-------+   |
    /  \  |   |       |   | <--- Upper Velocity Loop (Cyan #39E9FF)
   / 18°\ |   +-------+   |
  / Slant |        \      |
 /        |         \     | <--- Kinetic Sprint Leg (Crimson #FF3E55)
/         |   +      \    |
          +---|-------+---+
              |
              └────────────── Master Stem (Forward Slant 18°, Cyan Gradient)
```

### 5.1 Color Tokens & Hex Standards

| Token Name | Dark Mode Value | Light Mode Value | Tinted / Mono Value | Athletic Meaning |
| :--- | :--- | :--- | :--- | :--- |
| `icon.background.primary` | `#070B19` $\rightarrow$ `#0F172A` | `#FFFFFF` $\rightarrow$ `#F8FAFC` | `#1C1C1E` (iOS) / Transp (And) | Deep obsidian night track vs daylight arena |
| `icon.stem.primary` | `#39E9FF` $\rightarrow$ `#0EA5E9` | `#0284C7` $\rightarrow$ `#075985` | `#FFFFFF` (100% Lum) | Cybernetic kinetic energy & aerodynamic flow |
| `icon.leg.accent` | `#FF3E55` $\rightarrow$ `#BE123C` | `#E11D48` $\rightarrow$ `#9F1239` | `#CCCCCC` (80% Lum) | Olympic crimson drive power & heart rate surge |
| `icon.diamond.apex` | `#FBBF24` $\rightarrow$ `#F59E0B` | `#F59E0B` $\rightarrow$ `#D97706` | `#FFFFFF` (100% Lum) | Podium gold, personal record achievement |
| `icon.wings.secondary` | `rgba(57, 233, 255, 0.25)` | `rgba(2, 132, 199, 0.20)` | `rgba(255, 255, 255, 0.35)` | Supersonic wake slipstream |
| `icon.rim.specular` | `rgba(255, 255, 255, 0.12)` | `rgba(15, 23, 42, 0.08)` | `rgba(255, 255, 255, 0.15)` | Luxury cut-crystal glass bezel bevel |

---

## 6. Localization, Store Metadata & Screen Reader Semantics

The app icon and launch splash contain user-facing accessibility labels and store presence copy. In accordance with the project's **English-First** architecture, all strings have canonical English keys and Czech equivalents for `app_cs.arb`.

### 6.1 Screen Reader & Springboard Semantics

```json
{
  "@@locale": "en",
  "appLauncherName": "RunCyra",
  "appLauncherDescription": "RunCyra Athletics – Sprint timing, biometrics, and sovereign training engine",
  "splashLoadingAnnouncement": "RunCyra starting. Initializing kinetic engine.",
  "appStoreTitle": "RunCyra: Athletic Performance & Sprint Telemetry",
  "appStoreSubtitle": "Olympic-Grade Timing, Biometrics & Live HUD",
  "playStoreShortDescription": "Master your sprint speed, biometrics, and recovery with sovereign cyber-athletics telemetry."
}
```

```json
{
  "@@locale": "cs",
  "appLauncherName": "RunCyra",
  "appLauncherDescription": "RunCyra Atletika – Měření sprintu, biometrie a autonomní tréninkový systém",
  "splashLoadingAnnouncement": "Spouštění RunCyra. Inicializace tréninkového systému.",
  "appStoreTitle": "RunCyra: Atletický výkon a telemetrie sprintu",
  "appStoreSubtitle": "Olympijské měření rychlosti, biometrie a živý HUD",
  "playStoreShortDescription": "Zdokonalte svůj sprint, biometrii a regeneraci s telemetrií Cyber-Athletics Luxury."
}
```

---

## 7. Asset Inventory & Delivery Manifest

All master vector assets are generated in SVG and mirrored across canonical brand paths:

```
design-system/runcyra-athletics/brand/
├── icons/
│   ├── android_adaptive_foreground.svg       [108×108 dp, 72dp safe zone monogram + glow]
│   ├── android_adaptive_background.svg       [108×108 dp, obsidian gradient + radar rings]
│   ├── android_adaptive_background_light.svg [108×108 dp, daylight porcelain + slate rings]
│   ├── android_monochrome_icon.svg           [108×108 dp, single-tint silhouette for Monet]
│   ├── ios_app_icon_dark.svg                 [1024×1024 px master dark icon with specular rim]
│   ├── ios_app_icon_light.svg                [1024×1024 px master daylight icon]
│   └── ios_app_icon_tinted.svg               [1024×1024 px iOS 18 tinted luminance mask]
└── launch-screens/
    ├── launch_screen_android_dark.svg        [1080×2400 px, Android 12+ Splash API dark]
    ├── launch_screen_android_light.svg       [1080×2400 px, Android 12+ Splash API light]
    ├── launch_screen_ios_dark.svg            [1242×2688 px, 9:19.5 iPhone launch dark]
    └── launch_screen_ios_light.svg           [1242×2688 px, 9:19.5 iPhone launch light]
```

*(Canonical assets stored in `design-system/runcyra-athletics/brand/icons/` and `design-system/runcyra-athletics/brand/launch-screens/`.)*

---

## 8. Integration & Export Pipeline Commands

To generate production-ready PNG binaries from these master SVGs for Flutter and native project directories (when build phases are triggered), the following headless CLI workflows are prescribed:

```bash
# 1. Android Adaptive Icons (Foreground & Background)
npx @resvg/resvg-js design-system/runcyra-athletics/brand/icons/android_adaptive_foreground.svg -w 432 -h 432 android/app/src/main/res/drawable-xxxhdpi/ic_launcher_foreground.png
npx @resvg/resvg-js design-system/runcyra-athletics/brand/icons/android_adaptive_background.svg -w 432 -h 432 android/app/src/main/res/drawable-xxxhdpi/ic_launcher_background.png

# 2. iOS Master App Store Icon (1024x1024, 24-bit sRGB, no alpha)
npx @resvg/resvg-js design-system/runcyra-athletics/brand/icons/ios_app_icon_dark.svg -w 1024 -h 1024 ios/Runner/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png

# 3. Flutter Launcher Icons Package configuration (flutter_launcher_icons.yaml)
flutter_launcher_icons:
  android: true
  ios: true
  image_path: "design-system/runcyra-athletics/brand/icons/ios_app_icon_dark.svg"
  image_path_ios: "design-system/runcyra-athletics/brand/icons/ios_app_icon_dark.svg"
  image_path_ios_dark: "design-system/runcyra-athletics/brand/icons/ios_app_icon_dark.svg"
  image_path_ios_tinted: "design-system/runcyra-athletics/brand/icons/ios_app_icon_tinted.svg"
  adaptive_icon_background: "design-system/runcyra-athletics/brand/icons/android_adaptive_background.svg"
  adaptive_icon_foreground: "design-system/runcyra-athletics/brand/icons/android_adaptive_foreground.svg"
  adaptive_icon_monochrome: "design-system/runcyra-athletics/brand/icons/android_monochrome_icon.svg"
```

---

## 9. Alignment with Global Design Kits

- **`MASTER.md`:** Governs brand identity, Cyber-Athletics Luxury principles, and global directory topology.
- **`MOTION_KIT.md`:** Supplies the 300ms `t.exit` cross-fade curve (`easeCubicEmphasized`) bridging the native launch screen to Flutter widgets.
- **`DARK_MODE_KIT.md`:** Provides strict color parity between launcher backgrounds (`#030712` / `#F8FAFC`) and Flutter `surface_dark` / `surface_light`.
- **`ACCESSIBILITY_KIT.md`:** Ensures screen reader announcements and minimum contrast ratios on high-contrast home launchers.
- **`ONBOARDING_FLOW_KIT.md`:** Defines exact visual and coordinate continuity between the launch screen emblem and the welcome screen hero carousel.
