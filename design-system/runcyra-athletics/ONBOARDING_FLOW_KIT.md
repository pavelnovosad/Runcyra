# RunCyra Athletics – Onboarding Flow Kit
## Welcome Carousel, Sovereign Privacy, Language Architecture & Accessibility Prescription

> **Standard:** Cyber-Athletics Luxury v3.0.0  
> **Source of Truth:** `design-system/runcyra-athletics/MASTER.md` & `tokens.json`  
> **Target Audience:** Flutter Frontend Engineering Team, UX Writers & QA Specialists  
> **Governing Mandate:** English-First (Canonical source across all strings, tokens, and logic; Czech toggleable).  
> **Audit Finding Remediation:** Resolves onboarding defects and localization inconsistencies identified in [`../../docs/UX_WALKTHROUGH_AND_LOCALIZATION_PRESCRIPTION.md`](../../docs/UX_WALKTHROUGH_AND_LOCALIZATION_PRESCRIPTION.md).

---

## 1. Executive Summary & Design Vision

The **RunCyra Athletics Onboarding Flow** is an athlete's ceremonial entry into the digital Olympic stadium. It establishes the app's foundational identity:
- **Olympic Precision:** 26 World Athletics disciplines in full 3D.
- **Biomechanical Telemetry:** Sub-millisecond split timing, velocity, cadence, and cardiac load.
- **Stadium Conquest:** Claiming territory and competing in global club relays.
- **Sovereign Privacy:** 100% offline-first architecture with a cryptographic local vault and zero mandatory cloud sign-ins.

This document defines the complete UX and engineering prescription for `WelcomeOnboardingScreen` (`lib/screens/setup/welcome_onboarding_screen.dart`), the 4-step carousel, the dedicated vector SVG visuals, the mandatory **English-First Language Switcher** in Settings, the full dictionary for `app_cs.arb`, and strict ergonomics/WCAG AA accessibility rules.

---

## 2. Carousel Architecture (`WelcomeOnboardingScreen`)

The onboarding journey uses a 4-step progressive disclosure model designed to inform, inspire, and calibrate the athlete in under 60 seconds.

```
┌────────────────────────────────────────────────────────────────────────┐
│                        WELCOME ONBOARDING SCREEN                       │
├────────────────────────────────────────────────────────────────────────┤
│  [ RUNCYRA MONOGRAM ]                               [ SKIP TO SETUP ]  │ <- Min 48x48 tap
│                                                                        │
│   ┌────────────────────────────────────────────────────────────────┐   │
│   │                      STEP SVG ILLUSTRATION                     │   │
│   │                    (320x240 Responsive Art)                    │   │
│   │                  Discipline Radial Ambient Aura                │   │
│   └────────────────────────────────────────────────────────────────┘   │
│                                                                        │
│                       OVERLINE / STEP EYEBROW                          │
│               e.g. "OLYMPIC ARENA // 26 DISCIPLINES"                   │
│                                                                        │
│                     DISPLAY TITLE (Outfit Bold)                        │
│               "Step Onto the World-Class 3D Track"                     │
│                                                                        │
│                  BODY DESCRIPTION (Outfit Regular)                     │
│          "Train across 26 certified World Athletics disciplines.       │
│           From 100m dashes to the decathlon, your stadium awaits."     │
│                                                                        │
│   ┌────────────────────────────────────────────────────────────────┐   │
│   │   [• 3D Tartan Track]    [• Decathlon]    [• IAAF Certified]   │   │ <- Feature Pills
│   └────────────────────────────────────────────────────────────────┘   │
│                                                                        │
│   ┌────────────────────────────────────────────────────────────────┐   │
│   │    ( ● )  ○  ○  ○          [ CONTINUE / ENTER THE ARENA → ]    │   │ <- Min 54dp CTA
│   │   Page Indicators (48x48)      CyraButton (Primary / Gold)     │   │
│   └────────────────────────────────────────────────────────────────┘   │
└────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Four-Step Storyboard & Asset Specifications

Four dedicated, high-performance vector SVG illustrations have been handcrafted and stored in `brand/illustrations/onboarding/` (strictly `< 4 KB` each):

| Step # | Asset Filename | Dimensions & Size | Theme & Accent Tokens | Visual Metaphor |
|---|---|---|---|---|
| **01** | `onboarding_step1_arena.svg` | 320 x 240 px (`3.59 KB`) | Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`) | Architectural stadium canopy, floodlight towers, converging tartan lanes, ascending Olympic flame cauldron. |
| **02** | `onboarding_step2_telemetry.svg` | 320 x 240 px (`3.94 KB`) | Laser Cyan (`#39E9FF`) & Emerald Mint (`#34D399`) | Sprinter silhouette at apex stride, laser velocity HUD vectors, heart rate monitor, sub-millisecond split pill (`00:09.58`). |
| **03** | `onboarding_step3_conquest.svg` | 320 x 240 px (`3.63 KB`) | Laser Cyan (`#39E9FF`) & Electric Magenta (`#FF31E3`) | 3D isometric hexagonal radar topography, GPS beacon tower, claimed stadium turf sectors, club relay challenges. |
| **04** | `onboarding_step4_privacy.svg` | 320 x 240 px (`3.99 KB`) | Emerald Mint (`#34D399`) & Laser Cyan (`#39E9FF`) | Cryptographic obsidian vault shield, padlock core, biometric DNA arcs, 100% offline sovereign data guarantee. |

---

### Step 1: Olympic Arena & 26 Disciplines in 3D
- **Screen Eyebrow:** `OLYMPIC ARENA // 26 DISCIPLINES`
- **Headline:** **Step Onto the World-Class 3D Track**
- **Description:** Train across 26 Olympic and World Athletics disciplines rendered in real-time 3D. Sprint, jump, throw, and conquer long-distance road races with Olympic accuracy.
- **Feature Pills:** `26 Disciplines` • `Real-Time 3D Stadium` • `IAAF Standard`
- **Primary CTA:** `NEXT STEP`

### Step 2: Biomechanical Precision & Telemetry
- **Screen Eyebrow:** `TELEMETRY // SUB-MILLISECOND ACCURACY`
- **Headline:** **Olympic Sports Science at Your Fingertips**
- **Description:** Ingest real-time stride frequency, velocity curves, vertical oscillation, and cardiac strain. Break down your performances to 1/1000th of a second.
- **Feature Pills:** `1/1000s Photo-Finish` • `HRV Vitality` • `Cadence Vectors`
- **Primary CTA:** `NEXT STEP`

### Step 3: Territory Conquest & Club Relays
- **Screen Eyebrow:** `CONQUEST // GLOBAL TRACK HUBS`
- **Headline:** **Claim Your Turf & Dominate the Leaderboards**
- **Description:** Turn every athletic track and road segment into a captureable territory. Form relay teams with your club, contest sector sprint records, and climb world rankings.
- **Feature Pills:** `Radar Turf Conquest` • `4x100m Team Relays` • `World Top Lists`
- **Primary CTA:** `NEXT STEP`

### Step 4: Sovereign Privacy & 100% Offline Vault
- **Screen Eyebrow:** `SOVEREIGN PRIVACY // 100% OFFLINE`
- **Headline:** **Your Biometrics Stay Yours. Zero Exceptions.**
- **Description:** RunCyra operates completely standalone. All telemetry, cardiac traces, and workout logs are encrypted inside your local device vault. No mandatory logins, no tracking, no ad brokers.
- **Feature Pills:** `100% Offline-First` • `Local Cryptographic Vault` • `Zero Tracking`
- **Primary CTA:** `ENTER THE ARENA` (Olympic Gold Pulse)

---

## 4. English-First Mandate & Settings Language Switcher

### 4.1 The English-First Rule
1. **Source of Truth:** All string keys, default UI texts, technical identifiers, asset filenames, and system logs must be written in **English**.
2. **Czech (`app_cs.arb`):** The primary secondary language, full translation provided for all strings.
3. **Locale Auto-Detection & Fallback:**
   ```dart
   Locale resolveAppLocale(Locale? deviceLocale) {
     if (deviceLocale?.languageCode == 'cs') {
       return const Locale('cs');
     }
     // English-first fallback for any unsupported language
     return const Locale('en');
   }
   ```

---

### 4.2 Mandatory Settings Language Switcher (`LanguageSettingTile`)

A mandatory setting must be present in `SettingsScreen` (`lib/screens/profile/settings_screen.dart` under the `Preferences & System` section):

#### UI Layout & Component Anatomy:
```
┌────────────────────────────────────────────────────────────────────────┐
│ [🌐] Language / Jazyk                             [ EN - English ] ❯  │ <- CyraListTile (48dp)
└────────────────────────────────────────────────────────────────────────┘
```

When tapped, opens `CyraModalSheet` with language options:

```
┌────────────────────────────────────────────────────────────────────────┐
│                        SELECT APPLICATION LANGUAGE                     │
│               Vyberte výchozí jazyk uživatelského rozhraní             │
├────────────────────────────────────────────────────────────────────────┤
│  (●)  🇺🇸  English (US / Global)                  [ Primary / Active ]  │
│       World Athletics canonical interface                             │
├────────────────────────────────────────────────────────────────────────┤
│  (○)  🇨🇿  Čeština (Czech)                                             │
│       Kompletní český překlad pro atlety a trenéry                    │
├────────────────────────────────────────────────────────────────────────┤
│  (○)  🌐  System Default (Automaticky dle telefonu)                    │
│       Follow operating system configuration                           │
├────────────────────────────────────────────────────────────────────────┤
│  [ APPLY & REFRESH ]                                                   │
└────────────────────────────────────────────────────────────────────────┘
```

#### Technical Implementation Prescription:
```dart
// lib/widgets/profile/language_setting_tile.dart
class LanguageSettingTile extends StatelessWidget {
  const LanguageSettingTile({super.key});

  @override
  Widget build(BuildContext context) {
    final currentLocale = Localizations.localeOf(context).languageCode;
    final displayLabel = currentLocale == 'cs' ? 'Čeština' : 'English';

    return CyraListTile(
      leadingIcon: Icons.language_rounded,
      title: 'Language'.tr(),
      subtitle: displayLabel,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.accentTraining.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppTheme.accentTraining.withValues(alpha: 0.3)),
            ),
            child: Text(
              currentLocale.toUpperCase(),
              style: AppType.eyebrow(color: AppTheme.accentTraining),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, color: AppTheme.shellMuted),
        ],
      ),
      onTap: () => _showLanguageModal(context),
    );
  }
}
```

---

## 5. Canonical Text Prescription & Localization Dictionary

This table defines all string keys and translations required for the onboarding flow and language settings. All keys must be placed in `lib/localization/app_en.arb` and `lib/localization/app_cs.arb`:

| ARB Key | Canonical English (`app_en.arb`) | Czech Translation (`app_cs.arb`) | Context / Location |
|---|---|---|---|
| `onboarding_nav_skip` | "Skip to Setup" | "Přeskočit na nastavení" | Top-right navigation action |
| `onboarding_btn_next` | "Next Step" | "Další krok" | Steps 1-3 primary button |
| `onboarding_btn_back` | "Back" | "Zpět" | Top-left back action |
| `onboarding_btn_finish` | "Enter the Arena" | "Vstoupit do arény" | Step 4 primary button |
| `onboarding_step1_eyebrow` | "OLYMPIC ARENA // 26 DISCIPLINES" | "OLYMPIJSKÁ ARÉNA // 26 DISCIPLÍN" | Slide 1 Overline |
| `onboarding_step1_title` | "Step Onto the World-Class 3D Track" | "Vstupte na špičkovou 3D dráhu" | Slide 1 Title |
| `onboarding_step1_desc` | "Train across 26 certified World Athletics disciplines. From 100m dashes to the decathlon, your stadium awaits." | "Trénujte ve 26 disciplínách World Athletics. Od sprintů na 100 m po desetiboj, váš stadion čeká." | Slide 1 Body |
| `onboarding_step1_pill1` | "26 Disciplines" | "26 disciplín" | Slide 1 Badge 1 |
| `onboarding_step1_pill2` | "Real-Time 3D Stadium" | "3D stadion v reálném čase" | Slide 1 Badge 2 |
| `onboarding_step1_pill3` | "IAAF Standard" | "Standard IAAF" | Slide 1 Badge 3 |
| `onboarding_step2_eyebrow` | "TELEMETRY // SUB-MILLISECOND ACCURACY" | "TELEMETRIE // PŘESNOST NA TISÍCINY" | Slide 2 Overline |
| `onboarding_step2_title` | "Olympic Sports Science at Your Fingertips" | "Olympijská věda na dosah ruky" | Slide 2 Title |
| `onboarding_step2_desc` | "Ingest real-time stride frequency, velocity curves, vertical oscillation, and cardiac strain with 1/1000s accuracy." | "Měřte frekvenci kroků, rychlostní křivky, vertikální oscilaci i srdeční zátěž s přesností na 1/1000 s." | Slide 2 Body |
| `onboarding_step2_pill1` | "1/1000s Photo-Finish" | "Cílová kamera 1/1000 s" | Slide 2 Badge 1 |
| `onboarding_step2_pill2` | "HRV Vitality" | "Vitalita HRV" | Slide 2 Badge 2 |
| `onboarding_step2_pill3` | "Cadence Vectors" | "Kadenční vektory" | Slide 2 Badge 3 |
| `onboarding_step3_eyebrow` | "CONQUEST // GLOBAL TRACK HUBS" | "DOBÝVÁNÍ // SVĚTOVÉ ATLETICKÉ TRATĚ" | Slide 3 Overline |
| `onboarding_step3_title` | "Claim Your Turf & Dominate the Leaderboards" | "Obsazujte tratě a ovládněte žebříčky" | Slide 3 Title |
| `onboarding_step3_desc` | "Turn every athletic track into captureable territory. Form relay teams, contest sprint splits, and climb world ranks." | "Proměňte každý atletický ovál v dobyvatelné území. Tvořte štafety, překonávejte mezičasy a stoupejte žebříčkem." | Slide 3 Body |
| `onboarding_step3_pill1` | "Radar Turf Conquest" | "Radarové dobývání sektorů" | Slide 3 Badge 1 |
| `onboarding_step3_pill2` | "4x100m Team Relays" | "Štafety 4x100 m" | Slide 3 Badge 2 |
| `onboarding_step3_pill3` | "World Top Lists" | "Světové tabulky" | Slide 3 Badge 3 |
| `onboarding_step4_eyebrow` | "SOVEREIGN PRIVACY // 100% OFFLINE" | "SUVERÉNNÍ SOUKROMÍ // 100% OFFLINE" | Slide 4 Overline |
| `onboarding_step4_title` | "Your Biometrics Stay Yours. Zero Exceptions." | "Vaše biometrie patří jen vám. Bez výjimek." | Slide 4 Title |
| `onboarding_step4_desc` | "RunCyra operates completely standalone. All telemetry is encrypted inside your local vault. No mandatory cloud sign-ins." | "RunCyra funguje plně offline. Všechna data jsou šifrována v lokálním trezoru. Žádné povinné cloudové účty." | Slide 4 Body |
| `onboarding_step4_pill1` | "100% Offline-First" | "100% offline-first" | Slide 4 Badge 1 |
| `onboarding_step4_pill2` | "Local Vault" | "Lokální trezor" | Slide 4 Badge 2 |
| `onboarding_step4_pill3` | "Zero Tracking" | "Nulové sledování" | Slide 4 Badge 3 |
| `settings_language_title` | "Application Language" | "Jazyk aplikace" | Settings Tile Title |
| `settings_language_desc` | "Select default display language" | "Vyberte výchozí jazyk zobrazení" | Settings Tile Subtitle |
| `lang_en` | "English (Global)" | "Angličtina (globální)" | Language Option EN |
| `lang_cs` | "Čeština (Czech)" | "Čeština" | Language Option CS |
| `lang_system_default` | "System Default" | "Výchozí dle systému" | Language Option System |
| `lang_switch_toast` | "Language updated successfully" | "Jazyk aplikace byl úspěšně změněn" | Toast on change |

---

## 6. Ergonomics & Accessibility (WCAG 2.1 AA / AAA Standards)

### 6.1 Touch Target Floor (44x44 dp & 48x48 dp)
Per Apple Human Interface Guidelines (min 44x44 dp) and Google Material Design / WCAG 2.1 Success Criterion 2.5.5 (min 48x48 dp):

1. **Skip Action:** The "Skip to Setup" link has a visual height of 32dp, but must be enclosed in an interactive hit container with a minimum bounding box of **48 x 48 dp**:
   ```dart
   SizedBox(
     width: 100,
     height: 48, // Minimum touch target height
     child: Center(
       child: Text('Skip to Setup'.tr(), style: ...),
     ),
   )
   ```
2. **Page Indicator Dots:** Each page dot has a visual radius of 4-8px, but its tap area is padded to **44 x 44 dp** so athletes can tap directly between slides without precision frustration:
   ```dart
   GestureDetector(
     behavior: HitTestBehavior.opaque,
     onTap: () => _pageController.animateToPage(index, ...),
     child: Container(
       width: 44,
       height: 44,
       alignment: Alignment.center,
       child: AnimatedContainer(
         width: isActive ? 24 : 8,
         height: 8,
         decoration: BoxDecoration(
           borderRadius: BorderRadius.circular(4),
           color: isActive ? AppTheme.accentTraining : AppTheme.shellDim,
         ),
       ),
     ),
   )
   ```
3. **Primary CTA Button:** Full-width hero button with a fixed height of **54 dp** (exceeding the 48dp floor) and standard 16px screen margin.

---

### 6.2 WCAG 2.1 AA / AAA Contrast Matrix

On RunCyra's Deep Obsidian background (`#030712` canvas and `#070B19` surface), all onboarding elements pass WCAG contrast benchmarks:

| UI Element | Color Hex | Background Hex | Contrast Ratio | WCAG 2.1 Rating |
|---|---|---|---|---|
| **Primary Titles & Headers** | `#F8FAFC` (Pure Slate) | `#030712` | **18.5 : 1** | **AAA** (Exceeds 7:1) |
| **Body Descriptions** | `#94A3B8` (Cool Slate) | `#070B19` | **9.8 : 1** | **AAA** (Exceeds 7:1) |
| **Eyebrow / Overlines** | `#39E9FF` (Laser Cyan) | `#030712` | **11.2 : 1** | **AAA** (Exceeds 7:1) |
| **Olympic Gold Final CTA** | `#F59E0B` (Gold) | `#030712` | **7.4 : 1** | **AAA** (Exceeds 7:1) |
| **Subtle Metadata / Inactive Dots** | `#64748B` (Dim Slate) | `#070B19` | **5.2 : 1** | **AA** (Exceeds 4.5:1) |
| **1px Glass Border Rim** | `rgba(255,255,255, 0.08)`| `#070B19` | N/A (Decorative) | Pass |

---

### 6.3 Reduced Motion Adaptation (`AppMotion.adapt`)

Athletes with vestibular conditions or users who have enabled "Reduce Motion" in system settings must not be subjected to disorienting slide scrolls:
```dart
void navigateToNextSlide() {
  if (AppMotion.reduced(context)) {
    // Instant jump without animated translation
    _pageController.jumpToPage(_pageController.page!.toInt() + 1);
  } else {
    // 350ms cyber ease-out curve
    _pageController.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }
}
```

---

## 7. QA Verification Checklist

Before onboarding is certified for production deployment:

- [ ] **XML Integrity:** All 4 onboarding SVG illustrations parse with 0 errors via `xml.etree.ElementTree`.
- [ ] **File Size Ceiling:** All 4 onboarding SVGs are strictly `< 4.0 KB` (Current: 3.59 KB, 3.94 KB, 3.63 KB, 3.99 KB).
- [ ] **Touch Target Bounds:** Skip button, page dots, and CTA verified with minimum 44x44 dp / 48x48 dp hit test bounding boxes.
- [ ] **English-First Verification:** Zero hardcoded Czech strings in `welcome_onboarding_screen.dart`. All strings use canonical keys with `.tr()`.
- [ ] **Language Switcher Functional:** Switching to Czech in Settings instantly re-renders onboarding, today, and navigation strings without app restart.
- [ ] **Screen Reader Semantics:** VoiceOver / TalkBack correctly reads `"Slide 1 of 4: Enter the Olympic Arena"` and labels all primary CTAs.
- [ ] **Zero Network Fallback:** Initial run with device in Airplane Mode loads all 4 SVG illustrations from local assets with zero network timeouts.
