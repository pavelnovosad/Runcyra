# Today Dashboard Page Design Specification

> **Module:** Core Dashboard (`lib/screens/today_screen.dart`)  
> **Accent Signature:** Dynamic (defaults to Cyan `#39E9FF`, shifts to Gold `#F59E0B` for milestone streaks)

---

## 1. Purpose & Layout Architecture

The Today screen is the high-velocity morning command hub for the athlete. It must provide instant visual answers to three critical questions in under 3 seconds:
1. **What is my readiness and recovery state today?** (Readiness Score & HRV status)
2. **What is my primary training mission today?** (Suggested session or rest day)
3. **What is my current consistency momentum?** (Meaningful streak tile & community challenges)

### Layout Wireframe & Stacking Order

```
[Screen Header: Athlete Level Avatar + Greeting + Live Time/Weather Telemetry]
     ↓ (24px gap)
[Readiness & Energy Ring Hero: 3D Gauge with Glowing Head & Status Pill]
     ↓ (20px gap)
[Meaningful Streak Tile: Discipline / Protein / Sleep Progress Rings + Gold Glow]
     ↓ (24px gap)
[Today's Primary Workout Card: Sport Type Badge + Target Pace/HR + "Start" Action]
     ↓ (24px gap)
[Nutrition Fueling Bar: Carbs/Protein/Fats macro targets + Hydration Counter]
     ↓ (24px gap)
[AI Coach Directive Banner: Real-time biomechanical or tactical suggestion]
     ↓ (32px bottom buffer for Floating Glass NavDock)
```

---

## 2. Component Specifications

### 2.1 Readiness Ring Hero
- **Container:** `CyraCard` at `CyraElevation.e2`, with dynamic ambient glow based on readiness level:
  - 85 - 100: Emerald Glow (`#34D399`) "Prime Condition"
  - 65 - 84: Cyan Glow (`#39E9FF`) "Optimal Training"
  - 45 - 64: Amber Glow (`#FBBF24`) "Caution / Aerobic Only"
  - < 45: Crimson Glow (`#FF3E55`) "Rest & Active Recovery"
- **Typography:** Large 52px Barlow Condensed counter with "+4% vs 7d avg" delta pill.

### 2.2 Streak Tile
- **Glow:** Golden amber ambient glow (`#F59E0B`).
- **Icons:** Animated flame indicator with 3 micro progress dots.

### 2.3 Today's Workout Card
- **Background:** `linear-gradient(135deg, rgba(57, 233, 255, 0.08), rgba(255, 255, 255, 0.01))`
- **Accent Strip:** Left 4px border in `#39E9FF` with 8px blur glow.
- **CTA:** `CyraButton` primary with instant haptic pulse.
