# Wellness & Sports Science Labs Page Design Specification

> **Module:** Wellness & Trauma Recovery (`lib/screens/wellness/scientific_labs_screen.dart`, `gym_anatomy_atlas_screen.dart`, `trauma_lab_3d_screen.dart`)  
> **Accent Signature:** Electric Magenta (`#FF31E3`) & Healing Violet (`#8B5CF6`)

---

## 1. Purpose & Layout Architecture

The Wellness section powers deep sports medicine: Whole-body cryotherapy (-110°C), 3D anatomical muscular strain mapping, biomechanical tendon elasticity, and HRV parasympathetic tracking.

### Layout Hierarchy

```
[System Status Banner: Overall Muscle Load & Fatigue Score]
     ↓ (20px gap)
[3D Cyber Runner Anatomy Atlas: Interactive 3D GLB Model with Muscle Strain Overlays]
     ↓ (24px gap)
[Recovery Protocol Lab Cards: Cryo Chamber, Far-Infrared Sauna, Hydrotherapy, EMS]
     ↓ (24px gap)
[Biomarker Telemetry Grid: HRV rMSSD, Resting Heart Rate, Sleep Quality, Lactate Index]
```

---

## 2. Component Specifications

### 2.1 3D Anatomical Atlas Card
- **Height:** 320px minimum viewport.
- **Glass Shell:** Specular rim border with magenta glow.
- **Muscle Callouts:** Floating `CyraMetricPill` badges indicating strain percentage (e.g., "Hamstring 74% Load", "Achilles Optimal").
