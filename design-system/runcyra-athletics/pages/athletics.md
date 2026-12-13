# Athletics Hub & Stadium Page Design Specification

> **Module:** Athletics Hub & 3D Unity Simulation (`lib/screens/event_hub_screen.dart`, `unity_world_screen.dart`, `athletics_leaderboard_screen.dart`)  
> **Accent Signature:** Royal Blue (`#3778FF`) & Olympic Gold (`#F59E0B`)

---

## 1. Purpose & Layout Architecture

The Athletics Hub is where Olympic track & field disciplines (100m sprint, Fosbury Flop High Jump, Javelin, Pole Vault, Steeplechase) come to life through 3D physics, real-time leaderboard duels, and historical World Record ratifications.

### Layout Hierarchy

```
[Disciplines Carousel / Switcher: Sprint, Hurdles, Jumps, Throws, Combined]
     ↓ (20px gap)
[Discipline Showcase Banner: 3D Render / Hologram Canvas with Ambient Arena Floodlights]
     ↓ (20px gap)
[Personal Best vs World Record Radar: Graphic comparison delta]
     ↓ (24px gap)
[Leaderboard Podium Preview: 1st, 2nd, 3rd tier ranks with gold/silver/bronze halos]
     ↓ (24px gap)
[Live Simulation Button: "Enter 3D Stadium" with blue/cyan glowing gradient]
```

---

## 2. Component Specifications

### 2.1 Podium Cards
- **1st Place (Gold):** `#F59E0B` border glow, 32px height advantage, crown icon.
- **2nd Place (Silver):** `#CBD5E1` border glow, 16px height advantage.
- **3rd Place (Bronze):** `#D97706` border glow.

### 2.2 Telemetry HUD Overlay
- Uses semi-transparent glass tags with 0.85 opacity black base to ensure crisp legibility over 3D stadium renders.
