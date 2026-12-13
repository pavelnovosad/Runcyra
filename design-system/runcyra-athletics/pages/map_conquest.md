# GPS Map, Route Conquest & Spatial Running Page Design Specification

> **Module:** Outdoor GPS & Route Conquest (`lib/screens/map/map_screen.dart`, `shoewise_route_planner_screen.dart`, `meet_radar_screen.dart`, `training/ar_spatial_co_runner_screen.dart`)  
> **Accent Signature:** High-Contrast Neon Cyan (`#39E9FF`) & Tartan Red (`#FF3E55`)  
> **Standard:** Cyber-Athletics Luxury (Master Specification v3.0.0)

---

## 1. Purpose & Layout Architecture

The Map and Route module provides live outdoor GPS running navigation, shoe wear surface matching, local athletics track locator, and syndicate district territory conquests.

### Layout Wireframe & Stacking Order

```
[Full-Screen Map Viewport: High-contrast dark vector map tiles with 3D terrain]
     ↓ (Floating Glass HUD Overlays)
[Top Floating Header: Live GPS Accuracy Pill + Elevation + Weather Wind Vector]
     ↓
[Center Spatial Reticle: Athlete location cursor with direction heading cone]
     ↓
[Bottom Sheet Overlay (CyraCard):
   • Route Telemetry (Distance, Live Pace, Grade Adjusted Pace)
   • Shoe Wear Diagnostic (e.g. "Nike Vaporfly 3: 142km / 400km remaining")
   • Pacing Ghost Pacer delta ("+14m ahead of target split")]
     ↓
[Quick Route Controls: Pause/Resume CyraButton, Lap Marker, Map Style Switcher]
```

---

## 2. Component Specifications

### 2.1 Dark Map Tile Styling
- **Base Map:** Custom CartoDB Dark Matter / Mapbox Dark vector styling.
- **Roads / Paths:** Deep navy and obsidian lines (`#0F172A`, `#1E293B`).
- **Athletics Tracks:** Glowing Tartan Orange-Red lines (`#FF3E55`) highlighting 400m ovals and sprint straights.
- **Run Polyline:** Glowing Laser Cyan (`#39E9FF`) stroke width 5px with 8px Gaussian blur glow underneath.

### 2.2 Floating Telemetry HUD
- **Container:** Frosted glass pill with 24px blur and specular rim border.
- **Pace Display:** Massive 34px `Barlow Condensed` metric with real-time gradient color responding to aerobic zones.

### 2.3 Route Controls
- **Action Buttons:** Floating circular glass buttons (`CyraButton` circular variant) with haptic feedback on every tap.

---

## 3. Strict Rules & Anti-Patterns

- ❌ **No Light Mode Map Tiles:** Never default to bright Google Maps/OSM light tiles. Map tiles must match the obsidian aesthetic.
- ❌ **No Obscuring Navigation:** Bottom sheets must collapse into a minimal 68px telemetry bar on map scroll.
