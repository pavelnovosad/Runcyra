# Social Hub, Relay Challenges & Team Roster Page Design Specification

> **Module:** Social & Multiplayer Syndicate (`lib/screens/social/feed_screen.dart`, `relay_race_screen.dart`, `coop_raid_screen.dart`, `team_roster_screen.dart`, `weekly_aura_share_screen.dart`, `social_hub_screen.dart`)  
> **Accent Signature:** Neon Crimson (`#FF3E55`) & Electric Cyan (`#39E9FF`)  
> **Standard:** Cyber-Athletics Luxury (Master Specification v3.0.0)

---

## 1. Purpose & Layout Architecture

The Social module connects track clubs, syndicate relays, co-op raids, and peer benchmarks without the noise of generic social networks. It focuses strictly on athletic telemetry: split times, wattage, relay handoffs, and club leaderboards.

### Layout Wireframe & Stacking Order

```
[Screen Header: Club Crest + Active Syndicate Name + "RELAY RACE LIVE" Beacon]
     ↓ (18px gap)
[Syndicate Relay Banner: 4x100m or 4x400m Baton Progress Ring + Live Leg Timer]
     ↓ (20px gap)
[Aura Momentum Spotlight: Weekly Athlete Karma & Consistency Glow Avatar]
     ↓ (24px gap)
[Live Club Telemetry Feed: High-impact workout cards with GPS mini-maps & PR badges]
     ↓ (24px gap)
[Co-op Challenge Card: "10,000 km Track Conquest" Group Progress Bar]
     ↓ (24px gap)
[Team Roster Carousel: Active runners, current pacing pace-bands, online status]
     ↓ (32px bottom buffer for NavDock)
```

---

## 2. Component Specifications

### 2.1 Syndicate Relay Card
- **Container:** `CyraCard` at `CyraElevation.e3`, with pulsating Neon Crimson ambient glow (`#FF3E55`).
- **Visual Element:** 4-segment baton handoff bar indicating Leg 1 (Done), Leg 2 (Active), Leg 3 (Waiting), Leg 4 (Anchor).
- **Leg Telemetry:** Current runner avatar with live elapsed time in `Barlow Condensed` 34px Bold.
- **Haptic Interaction:** Double-tap to send "Virtual Baton Cheers" triggers `HapticFeedback.heavyImpact()`.

### 2.2 Feed Workout Card
- **Container:** `CyraCard` with specular rim border (`rgba(255, 255, 255, 0.08)`).
- **Header:** Athlete avatar (44px squircle), name in `Outfit` 16px SemiBold, discipline pill (`CyraBadge`) in neon accent.
- **Hero Stats:** 3-column split: Distance (km), Average Pace (min/km), Heart Rate (bpm) in `Barlow Condensed` 28px SemiBold.
- **GPS Path:** Dark-mode vector polyline with gradient from Laser Cyan (`#39E9FF`) to Neon Crimson (`#FF3E55`) on dark map tile.
- **Reactions:** Tactile high-five button (`CyraButton` ghost variant) with immediate micro-scale spring (0.94) and particle burst.

### 2.3 Weekly Aura Share Card
- **Export Mode:** 9:16 vertical story format for Instagram / Strava / Apple Messages.
- **Background:** Deep obsidian radial gradient with athlete's personal discipline aura.
- **Data Callouts:** Total kilometers, elevation gain, recovery readiness average, and personal bests ratifications.

---

## 3. Strict Rules & Anti-Patterns

- ❌ **No Cluttered Comments:** Discussion is telemetric and celebratory (split reactions, kudos, segment challenges).
- ❌ **No Slow Loading Feeds:** Feed items must paginate lazily with cached local database backing.
- ❌ **No Un-themed Avatars:** Avatars must be framed in 1px specular glass squircles with optional online neon halos.
