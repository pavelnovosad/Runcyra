# Nutrition & Metabolic Fueling Page Design Specification

> **Module:** Nutrition OS & Metabolic Engine (`lib/screens/nutrition/nutrition_screen.dart`, `recipe_hub_screen.dart`, `recipe_builder_screen.dart`, `barcode_scanner_screen.dart`, `nutrition_command_center_screen.dart`, `glucose_command_center_screen.dart`)  
> **Accent Signature:** Emerald Mint (`#34D399`) & Deep Bio-Green (`#10B981`)  
> **Standard:** Cyber-Athletics Luxury (Master Specification v3.0.0)

---

## 1. Purpose & Layout Architecture

The Nutrition module is the Olympic athlete's metabolic command center. It calculates glycogen replenishment, protein synthesis windows, electrolyte balance, and glycemic stability. It provides instant meal logging and real-time macronutrient telemetry.

### Layout Wireframe & Stacking Order

```
[Screen Header: "METABOLIC COMMAND" Eyebrow + Day Selector + Quick Scanner Action]
     ↓ (20px gap)
[Daily Energy & Macro Hero Card: Glowing Glycogen / Calorie Ring + Macro Bars (Carbs, Protein, Fat)]
     ↓ (20px gap)
[Hydration & Electrolyte Status: 3D Fluid Cylinder + Sodium / Potassium / Magnesium Trackers]
     ↓ (24px gap)
[Meal Timeline Grid: Breakfast, Pre-Workout, Intra-Workout, Post-Workout Recovery, Dinner]
     ↓ (24px gap)
[Continuous Glucose Monitor (CGM) Spike Radar: Glucose curve + Lactic threshold correlation]
     ↓ (24px gap)
[Quick Log Action Bar: CyraButton Bar (Barcode Scanner, Recipe Hub, Custom Food)]
     ↓ (32px bottom buffer for NavDock)
```

---

## 2. Component Specifications

### 2.1 Daily Energy & Macro Ring Hero
- **Container:** `CyraCard` at `CyraElevation.e2`, with dynamic emerald glow (`#34D399`, glow strength `1.2`).
- **Surface Recipe:** Frosted obsidian glass gradient `linear-gradient(135deg, rgba(52, 211, 153, 0.08), rgba(255, 255, 255, 0.01))`, backdrop blur 18px, 1px specular border `rgba(52, 211, 153, 0.18)`.
- **Primary Metric:** Massive 52px `Barlow Condensed` ExtraBold counter showing remaining kcal with "+240 kcal workout bonus" delta pill.
- **Macronutrient Progress Bars:**
  - **Protein:** Emerald Mint (`#34D399`) – 2.0g/kg lean body mass target.
  - **Carbohydrates:** Laser Cyan (`#39E9FF`) – High-glycemic replenishment mode.
  - **Lipids / Fats:** Olympic Amber (`#FBBF24`) – Essential hormone synthesis base.
- **Micro-Interactions:** Tap on any macro bar triggers `HapticFeedback.selectionClick()` and expands amino-acid / fiber breakdown.

### 2.2 Hydration & Electrolyte Tile
- **Container:** `CyraCard` with deep cyan/emerald gradient border.
- **Water Tracker:** 24px Barlow Condensed counter with quick `+250ml` and `+500ml` tactile touch pills.
- **Electrolyte Indicators:** 3 micro pills for Sodium (`Na+`), Potassium (`K+`), and Magnesium (`Mg2+`) with status dots (Optimal / Depleted / Surfeit).

### 2.3 Meal Timeline Cards (`CyraListTile`)
- **Structure:** Left glowing dot reflecting timing relation to workout (Green = Pre-fuel, Cyan = Post-workout 45min window).
- **Typography:** Meal title in `Outfit` 16px SemiBold, caloric split in `Barlow Condensed` 18px Bold.
- **Swipe Actions:** Haptic swipe left to duplicate or delete; tap to inspect micronutrient density.

### 2.4 Quick Action Controls
- **Barcode Scanner:** `CyraButton` with camera viewfinder icon and emerald pulse indicator.
- **Recipe Engine CTA:** Ghost variant `CyraButton` linking directly to offline 150+ high-performance sports meals.

---

## 3. Strict Rules & Anti-Patterns

- ❌ **No Flat Generic Food Colors:** Never use raw `Colors.green` or `Colors.orange`. Always use `--color-accent-nutrition` (`#34D399`) and semantic token colors.
- ❌ **No Clunky Dropdown Pickers:** Use `CyraSegmentedControl` or `CyraModal` bottom sheets.
- ❌ **No Unbuffered Layout Shift:** Show `CyraSkeleton` meal cards during local database hydration.
