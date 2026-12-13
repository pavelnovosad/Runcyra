# RunCyra Art Bible — Visual Direction & Identity

## 1. Visual Identity
- One clear visual identity: "Broadcast Sports Premium" — real-world athletics through the lens of a elite TV broadcast package. Not cartoon. Not hyper-realistic. Stylized realism with data-driven UI.
- Brand language pillars: Performance precision, Legacy prestige, Athletic intensity, Mobile clarity

## 2. Core Palette
Reference RunCyraDesignSystem.cs for exact hex values. Describe:
- UI Charcoal family (#141619 to #2E3340 range)
- Broadcast accent family (electric cyan #00D1FA primary)
- Prestige gold family (#FAD138 medal gold)
- Race urgency red (#FA382E)
- Track burnt-sienna (#C75230)
- Infield grass (#386A2E)

## 3. Material Standards
### Tartan Track
- Dry: smoothness 0.42, metallic 0.04, albedo warm sienna
- Wet: smoothness 0.74, visible specular streaks, darkened 30%
- Lane lines: never exceed 0.96 luminance to prevent blow-out

### Concrete
- Albedo value 0.58, roughness 0.86
- Sunlight: warm grey, subtle variation
- Rain: desaturate 15%, add specular gleam

### Metal (structural)
- Dark structural: albedo 0.12, smoothness 0.58
- Brushed highlight: albedo 0.62, smoothness 0.72
- Night: cool blue-grey shift with reflection of floodlights

### Glass
- Tint alpha 0.55, smoothness 0.94
- Bright weather: blue-sky reflection dominant
- Overcast: muted silver, still legible

### Gold Accents
- Roughness 0.22, metallic 0.88
- Used only on: medals, trophy, prestige badges, championship kit trim, world-tier sponsor boards

## 4. Visual Targets by Condition

### Campus Daytime
Reference: Stanford University campus meets Nike World HQ
- Sky: bright blue with slight haze at horizon
- Shadows: crisp, 45-degree angle
- Grass: bright maintained green
- Concrete: warm medium-grey

### Stadium Daytime
Reference: Paavo Nurmi Stadium / Bislett Games
- Bowl: layers of blue seats with white sponsor breaks
- Track: saturated sienna against white lane lines
- Sky: framed by upper roof edge

### Dusk Meets
Reference: Lausanne Diamond League
- Directional: warm orange from low west, cool fill from east
- Track: lit from above-left, golden warm tones
- Crowd: silhouetted in upper tiers, backlit glow

### Night Championship
Reference: Khalifa International Stadium (World Athletics)
- Floodlights: 4-8 towers at 28m, 4200K warm white
- Track: bright red-orange fully under light
- Sky: deep navy, visible crowd glow
- Emissives: LED ribbon, sponsor boards, scoreboard — restrained

### Rain Conditions
Reference: Zurich Letzigrund 2019 footage
- Fog density increased
- All surfaces darkened and glossed
- Puddle-reflect ambient only (no screen-space)
- Crowd umbrellas break color monotony

### Heat Conditions
Reference: Doha 2019 World Championships
- Ambient slightly desaturated, heavy warm tint
- Heat shimmer scale 0.6 above track
- Shadows harder and shorter (high sun)

### Cold Conditions
Reference: European indoor meets / cold spring racing
- Contrast crisp, shadows deep
- Cold breath visible near athletes
- Sky: pale grey-blue overcast or clear crisp blue

## 5. Zone Identity Guide
| Zone | Landmark Shape | Hero Color | Hero Lighting |
|------|---------------|-----------|---------------|
| Stadium | Oval bowl with roof edge | Sienna track | Floodlight towers |
| Lab | Curved glass front | Clinical cyan | Interior glow |
| Shop | Glazed showcase walls | Brand white/gold | Warm retail spot |
| Museum | Dome or arch over entrance | Prestige gold | Warm uplighting |
| Gym | Industrial steel facade | Power red | High-key cold white |
| Recovery | Calm timber/glass | Spa sage green | Warm diffuse |
| Coach | Tower or angular office | Authority navy | Focused desk light |
| Nutrition | Open-plan glass counter | Fresh green | Bright clean |
| Travel | Open concourse with boards | Journey blue | Backlit signage |
| Media | Broadcast tower / screens | Spotlight amber | Camera flash pops |

## 6. Stadium Color Hierarchy
1. Track (highest saturation — focal point)
2. Infield grass (supporting green)
3. Seating (tier of blues, 3 values)
4. Facade (neutral concrete/metal — recede)
5. Roof (lightest neutral — frame sky)
6. Sky (background, never compete)

## 7. Sponsor Graphics Guide
- Local tier: simple logo on 1 board near start/finish, modest size
- National tier: 3-4 boards evenly spaced, moderate size
- Continental: full perimeter board system, animated elements
- World: full LED system, variable content, flashing moments for wins

## 8. Race HUD Overlay Guide
- Top banner: 52px height, PanelDark 92% opacity, meet name left / event right
- Timer: 48pt display font, BroadcastPrimary, right-aligned
- Fill bars: 8px height bars, never block runner view
- Status messages: centered overlay with 88% opacity, never full-screen
- Finish panel: bottom 40% of screen max, hero time in display font

## 9. Shop Presentation
- Background: dark charcoal with subtle vignette
- Pedestal: elevated platform with soft rim light
- Preview rotation: 8 seconds per revolution
- Backdrop color by rarity (common=dark, rare=dark blue, epic=dark purple, championship=dark gold)
- "NEW" badge: BroadcastPrimary top-right corner

## 10. Museum Presentation
- Dark warm interior, heritage lighting
- Trophy case: warm uplighting with gold emissive glow
- PR wall: illuminated white panels with athlete data
- Season timeline: left-to-right scrolling strip

## 11. Camera Framing Guide
- Race: follow runner at shoulder height 1.8m, slight lead ahead of athlete
- Start: low angle (0.6m) looking up track, slight foreground blur
- Finish: long-lens (telephoto feel), runner fills 35% of frame width
- Campus: aerial 45-degree angle, stadium visible in frame
- Shop preview: slightly below eye-level, hero athlete centered

## 12. Reference Boards (Description)
Reference images should be collected for: campus (sports university campus), stadium bowls (Diamond League venues), concourse interiors (modern stadium clubs), sports retail (Nike Flagship / NRC stores), sports science labs (Nike Sports Research Lab), athlete museums (Jesse Owens Museum / Athletics Hall of Fame), floodlit tracks (Monaco night), sprint broadcast packages (BBC Athletics, ARD, World Athletics TV), hurdle races (Stockholm 2023), middle distance (Eugene Hayward Field), jump events (Diamond League long jump pit), throw events (hammer cage setup), world championship graphics (Doha 2019, Budapest 2023 identity).

## 13. Visual Review Checklist

### Per Scene
- [ ] All materials reference RunCyraDesignSystem values
- [ ] No pure black (#000000) or pure white (#FFFFFF) surfaces
- [ ] Stadium readable from campus camera angle
- [ ] HUD legible at 375×667 (iPhone SE)
- [ ] Night mode: floodlights visible, track readable, runner not lost

### Per Overlay
- [ ] Panel opacity allows background depth
- [ ] Text passes 4.5:1 contrast on dark panels
- [ ] Touch targets ≥ 88px
- [ ] No text overflow at 375px width
- [ ] Finish panel never covers >40% of screen

### Per Athlete Look
- [ ] Silhouette readable at 50m camera distance
- [ ] Kit color does not clash with track sienna
- [ ] Bib number legible at gameplay distance
- [ ] Spike plate visible from side camera

### Per Weather State
- [ ] Runner visible through fog
- [ ] Lane lines not blown out
- [ ] HUD dark panels still contrast against sky
- [ ] Track and grass distinguishable (not same value)

### Per Meet Tier
- [ ] Local: modest scale, no LED ribbon, muted palette
- [ ] National: clean and modern, national colors present
- [ ] Continental: ambitious architecture, sponsor boards active
- [ ] World: landmark quality, night mode, all effects present
