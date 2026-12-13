# Command Deck Page Design Specification

> **Module:** System Operating Center (`lib/screens/command_deck_screen.dart`, `widgets/spotlight_command_bar.dart`)  
> **Accent Signature:** High-Contrast Neon Multi-Spectral HUD

---

## 1. Purpose & Layout Architecture

The Command Deck is the technical HUD of RunCyra for power users and coaches. It provides telemetry, diagnostics, quick system jumps, API synchronizations, and quick workout logging.

### Layout Hierarchy

```
[Spotlight Search & Command Bar: Instant query / command dispatcher]
     ↓ (18px gap)
[Quick Action Grid: 2x3 Glass Grid with glowing icon chips]
     ↓ (24px gap)
[Live Telemetry Stream: Real-time sensor feed, GPS lock, biometric heart rate bridge]
     ↓ (24px gap)
[Subsystem Status Matrix: Database sync, Unity 3D bridge, WADA ABP log, Weather API]
```

---

## 2. Component Specifications

### 2.1 Quick Action Grid
- 6 standard quick tiles: "Log Run", "Quick Cryo Session", "Sync Strava", "Record PB", "Calibrate Shoes", "AI Coach Q&A".
- Each tile features an ambient glow of the target module upon touch.
