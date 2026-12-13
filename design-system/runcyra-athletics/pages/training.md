# Training Shell & Workouts Page Design Specification

> **Module:** Training Engine (`lib/screens/training/training_shell.dart`, `training_log_screen.dart`, `training_session_detail_screen.dart`)  
> **Accent Signature:** Laser Cyan (`#39E9FF`) with Pace Zone multi-spectrum

---

## 1. Purpose & Layout Architecture

The Training module manages athletic planning, GPS route playback, heart rate & pace zone distribution, and Strava-style split breakdowns.

### Layout Hierarchy

```
[Training Shell Tab Bar: Calendar / Plan / Log / Split Analysis]
     ↓ (20px gap)
[Weekly Training Volume Card: Km Total + Hours + Acute:Chronic Load Ratio Gauge]
     ↓ (20px gap)
[Zone Distribution Visualizer: Z1 Active Recovery to Z5 Anaerobic Max Bars]
     ↓ (24px gap)
[Recent Sessions Feed: CyraListTile with Glowing Sport Icon & Split Mini-Pills]
```

---

## 2. Component Specifications

### 2.1 Zone Visualizer Card
- **Zone 1 (Recovery):** Slate Cyan (`#38BDF8`)
- **Zone 2 (Aerobic Base):** Emerald Mint (`#34D399`)
- **Zone 3 (Tempo):** Olympic Amber (`#FBBF24`)
- **Zone 4 (Threshold):** Radiant Orange (`#FB923C`)
- **Zone 5 (Anaerobic Peak):** Neon Crimson (`#FF3E55`)
- Each zone displays time spent (e.g. `28m 42s`) with percentage progress bar and glow head.

### 2.2 Split Breakdown Table
- Alternating row opacity: 0.04 and 0.01.
- Fastest split marked with glowing gold badge ("PR SPLIT 3:12/km").
