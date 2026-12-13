# Onboarding, Setup & Athlete Academy Page Design Specification

> **Module:** New Athlete Introduction & Calibration (`lib/screens/setup/welcome_onboarding_screen.dart`, `character_creation_screen.dart`, `athlete_academy_screen.dart`)  
> **Accent Signature:** Royal Blue (`#3778FF`), Laser Cyan (`#39E9FF`) & Olympic Gold (`#F59E0B`)  
> **Standard:** Cyber-Athletics Luxury (Master Specification v3.0.0)

---

## 1. Purpose & Layout Architecture

The Onboarding and Setup experience establishes the high-stakes, Olympic-grade tone of RunCyra from the very first frame. It introduces the user to offline privacy, configures athletic baseline parameters, and calibrates the athlete avatar for the 3D stadium.

### Layout Wireframe & Stacking Order

```
[Cinematic Video / 3D Canvas: Olympic Stadium Track under Stadium Floodlights]
     ↓ (Overlaid HUD)
[RunCyra Monogram + Brand Wordmark: 120ms staggered entrance with specular shine]
     ↓ (24px gap)
[Value Proposition Carousel:
   • 26 Olympic Track & Field Disciplines in 3D
   • Deep Metabolic & HRV Sports Science
   • 100% Offline Standalone & Sovereign Privacy]
     ↓ (28px gap)
[Interactive Stepper Form (CyraInput fields):
   • Athlete Name & Country/Club Affiliation
   • Primary Discipline Selection (Sprints / Mid-Distance / Jumps / Throws)
   • Biometric Baselines (Height, Weight, Age, Resting HR)]
     ↓ (32px gap)
[Primary Action: "ENTER THE ARENA" CyraButton with Olympic Gold Pulse]
```

---

## 2. Component Specifications

### 2.1 Hero Cinema Canvas
- **Background:** `AppCinematicBackground` variant `athletics` or live WebGL/Metal 3D stadium render with volumetric lens flare.
- **Lighting:** Dynamic spotlight following device tilt via gyroscope (`Transform` matrix based on accelerometer).

### 2.2 Discipline Selector Carousel
- **Items:** 5 discipline families: Sprint (`#39E9FF`), Hurdles (`#FF3E55`), Jumps (`#8B5CF6`), Throws (`#F59E0B`), Distance (`#34D399`).
- **Cards:** 140px tall frosted glass cards with 3D discipline gear icon (Spikes, Hurdle, High Jump Crossbar, Javelin).
- **Selection State:** Active item expands to 1.05 scale with border glow matching discipline accent and `HapticFeedback.mediumImpact()`.

### 2.3 Input Form Controls (`CyraInput`)
- **Fields:** Dark translucent pill inputs with glowing cyan focus ring and floating label in `Outfit` 13px.
- **Validation:** Instant inline indicator (Green checkmark for valid inputs; subtle crimson glow for invalid entries).

### 2.4 Primary CTA Button
- **Height:** 54px full-width hero button (`CyraButton`).
- **Styling:** Linear gradient from Laser Cyan (`#39E9FF`) to Royal Blue (`#3778FF`) with high-contrast obsidian typography.
- **Press Down:** 0.95 scale with haptic impulse.

---

## 3. Strict Rules & Anti-Patterns

- ❌ **No Generic White Onboarding Slides:** The onboarding must never use light themes or sterile minimalist flat white illustrations. It must be an immersive night-stadium experience.
- ❌ **No Mandatory Account Creation:** Offline mode must be the default. No forcing user to enter email or passwords.
- ❌ **No Unskippable Animations:** Respect `AppMotion.adapt` and accessibility settings.
