# RunCyra Production Roadmap

> Items 901–1000 of the RunCyra upgrade plan. This roadmap covers all remaining production work from the current foundation through live content infrastructure. Each stage has a fixed scope, explicit success criteria, and a clear out-of-scope boundary to prevent scope creep.

---

## Stage 0 — Foundations (Current)

### Goals
Confirm that the core playable loop and supporting systems are stable and ready to receive polish. Everything listed here must be considered "done and locked" before Stage 1 work begins.

### What Is Already Built
- **Race loop** for all eight disciplines: 60m, 100m, 200m, 400m, 800m, 1500m, 110m Hurdles, 400m Hurdles
- **Career system** with progression structure, meet scheduling, and stat tracking
- **Campus hub** with 10 distinct zones selectable from the main camera
- **Replay system** with basic playback after each race
- **Weather effects** (rain, fog, overcast, clear) spawning and despawning correctly
- **Audio hooks** plumbed through the race loop (no final assets yet)
- **Post-processing** stack active on the URP renderer (bloom, depth of field, vignette)
- **URP materials** on all geometry (no legacy built-in shaders remaining)
- **ScriptableObject catalog** for disciplines, opponents, meets, equipment, sponsors, and achievements
- **Save system v5** with migration path from v1 through v5
- **Flutter bridge** for shell communication, leaderboard surface, and IAP signaling

### Key Deliverables
- [ ] All eight race disciplines produce a valid finish time and persist it to save
- [ ] Campus hub opens without null reference exceptions in any zone
- [ ] Save system round-trip confirmed (write → quit → reopen → data intact)
- [ ] ScriptableObject catalog passes FindDiscipline / FindMeet for all known IDs
- [ ] URP pipeline verified via batchmode compile check

### Success Criteria
- Zero null reference exceptions on a cold launch → campus → race → finish → replay → campus flow
- Save file written by v1 loads correctly under v5 migration
- All eight disciplines appear in the catalog with non-null assets

### Not In Scope for Stage 0
- Final art assets of any kind
- Real audio files
- Monetization integration
- Localization
- Performance optimization passes

---

## Stage 1 — Visual Polish Pass (Next 4 Weeks)

### Goals
Bring all existing placeholder materials and geometry to a broadcast-quality visual standard using the RunCyraDesignSystem color and material values. No new gameplay features are added. Every visual change must pass `IsTrackReadable()` and `ValidateHUDReadability()` before being considered complete.

### Key Deliverables

#### Visual Materials
- [ ] Tartan track surface: calibrated base hue, lane line brightness within readable range, no blown-out whites under stadium floods
- [ ] Concrete infield and apron: surface roughness/metallic values match reference, no pure black shadowed areas
- [ ] Glass surfaces (scoreboard panels, skyboxes): fresnel falloff tuned, emissive enabled only for approved glass elements
- [ ] Metal surfaces (starting blocks, hurdle frames, poles): metallic 0.9+, roughness 0.2–0.35, no hardcoded color overrides

#### Stadium Architecture
- [ ] Tier variant configs applied (Tier 1 local, Tier 2 regional, Tier 3 national, Tier 4 world) — seating color, facade material, and ribbon LED brightness differ per tier
- [ ] Seating color palette correct per tier config (no default grey remaining)
- [ ] Facade fin geometry receives correct material per tier
- [ ] LED ribbon emissive intensity calibrated so it reads at day and night without oversaturation

#### Campus World
- [ ] Landscaping props (grass patches, hedges, planters) placed and scaled in all 10 zones
- [ ] Environment props (benches, bollards, signage) consistent with zone identity
- [ ] NPC crowd loops active in hub (idle breathe, ambient walk cycles)
- [ ] Lighting poles casting directional shadows consistent with time-of-day preset

#### Athlete Appearance
- [ ] Body proportions adjusted to final reference silhouette (no exaggerated head or limb scaling)
- [ ] Kit seam lines visible at race camera distance without aliasing
- [ ] Bib number system active: bib mesh present, number texture slot populated from career data

#### HUD
- [ ] Broadcast-style panel layout: event name, round label, wind reading, split time
- [ ] Timer font size 48px minimum, high-contrast background pill behind digits
- [ ] Split readability: 1–8 place labels visible at 375px screen width without overlap

### Success Criteria
- All materials pass a side-by-side review against the RunCyraDesignSystem reference sheet with no hardcoded color values in non-DesignSystem code paths
- Stadium renders at all four tier configs without missing materials or incorrect seating colors
- Athlete bib number renders correctly for three different career names (short, medium, long)
- HUD passes contrast check: all text elements 4.5:1 minimum on their panel backgrounds

### Not In Scope for Stage 1
- Real texture assets (replacement handled in Stage 6)
- Mocap animation integration
- New gameplay mechanics
- Audio asset integration
- Performance optimization (draw call budgeting is Stage 5)

---

## Stage 2 — Race Depth Pass (Weeks 5–8)

### Goals
Make every race discipline feel complete as a competitive experience. AI opponents must have distinct, believable behavior profiles. All scoring, legality, and replay features must be production-ready by end of this stage.

### Key Deliverables

#### AI Behavior Profiles
- [ ] Each of the eight disciplines has at least three AI difficulty profiles wired to `OpponentProfileSO`: aggressive front-runner, cautious pacer, and late-kick specialist
- [ ] AI opponents placed correctly in all eight lane/field positions at race start
- [ ] AI pacing responds to race distance (sprints: full effort, 1500m: paced with kick)

#### Discipline Completeness
- [ ] All 8 sprint/hurdle/middle-distance disciplines fully playable end-to-end with legal finish times
- [ ] Hurdle disciplines: clearance detection, stride pattern enforcement, knock-down penalty applied
- [ ] Middle-distance disciplines: lap counter, split display per lap, pace indicator

#### Field Event Prototypes
- [ ] Long jump: approach run, takeoff zone trigger, distance measurement, foul line detection
- [ ] High jump: approach arc, bar height progression, clearance/knockdown result
- [ ] Shot put: rotation control scheme prototype, release angle, distance scoring
- [ ] Pole vault: approach, plant trigger, clearance mechanic prototype
- [ ] Discus: rotation and release mechanic prototype, sector legality check
- [ ] Javelin: run-up, release angle control, distance scoring

#### Round System
- [ ] Heat / semifinal / final round progression implemented for sprint disciplines
- [ ] Automatic qualification logic (top N advance, next N by time)
- [ ] Round label shown in HUD and finish panel

#### Legality and Rules
- [ ] Wind reading fully enforced: wind-aided results flagged with `w+X.X` notation, ineligible for PR
- [ ] Reaction time DQ: reaction < 0.100s triggers disqualification with explicit panel message
- [ ] False start rule: first false start is warning (disciplines using warning rule); second is DQ

#### Replay and Comparison
- [ ] Replay scrub bar: tap to pause, drag to scrub, tap again to resume
- [ ] Ghost PB runner: transparent silhouette overlaid on replay showing personal best from save data
- [ ] Post-race debrief rich panel: split table, wind reading, reaction time, place, PR delta, qualifies-for-next-round indicator

### Success Criteria
- All 8 disciplines complete a race without null refs and produce a legal or flagged time
- Round progression moves a player from heat → semifinal → final in a sprint discipline
- Ghost PB appears in replay when a previous PB exists in save data
- Reaction DQ triggers correctly when reaction time is injected below 0.100s in test

### Not In Scope for Stage 2
- Mocap animation (Stage 6)
- Final audio for start pistol, crowd, or footsteps (Stage 4)
- Field events as full competitive career disciplines (prototypes only)
- Localization of discipline names or legal notices

---

## Stage 3 — Career Fantasy Pass (Weeks 9–12)

### Goals
Transform the career from a mechanical stat tracker into a narrative experience the player wants to return to daily. Every major milestone should feel earned and memorable. Campus and zone upgrades must visually reflect progression.

### Key Deliverables

#### Season Narrative Beats
- [ ] Opening season intro sequence: coach dialogue, goal-setting screen, first meet invitation
- [ ] Mid-season check-in: performance review panel, optional training redirect
- [ ] End-of-season summary: career stats, trophies earned, season highlights reel (static cards)
- [ ] Off-season transition: recovery narrative beat, training camp choice screen

#### Meet Invitation Fantasy
- [ ] Invitation arrives as a styled card in the inbox UI with meet tier color coding
- [ ] Acceptance/decline choice with consequence preview (sponsor visibility, ranking points)
- [ ] Pre-meet hype moment: stadium crowd count preview, rival profile preview

#### Contract Signing Fantasy
- [ ] Sponsor contract offer presented as a full-screen branded moment
- [ ] Contract terms displayed (duration, milestone bonuses, equipment kit unlock)
- [ ] Signing animation / confirmation moment before returning to hub

#### Museum Payoff
- [ ] Trophy case populates with 3D trophy prop for each championship win
- [ ] PR wall updates live after each race with animated number swap
- [ ] Achievement unlock moment: full-screen flash card with achievement name and icon

#### Fan Milestone Moments
- [ ] Follower count milestone cards (1K, 10K, 100K, 1M) presented as social feed snapshots
- [ ] Press quote cards appear after breakthrough performances
- [ ] Hall of fame nomination tease at career-long milestones

#### Campus Transformation
- [ ] Each of the 10 zones has at least 3 visual states tied to career progression level
- [ ] Zone upgrade transition plays a brief before/after reveal animation
- [ ] Zone upgrade storytelling: short text blurb explaining what changed and why

#### Daily Challenge System
- [ ] Challenge card appears in hub each day with clear goal, reward, and expiry
- [ ] Challenge types: time target, beat rival, wind-legal PR, no false start
- [ ] Streak counter displayed on challenge card (current streak, best streak)
- [ ] Streak break moment handled gracefully: encouragement message, streak reset, no data loss

### Success Criteria
- A full season can be played from opening narrative → meets → end summary → off-season without any flow-breaking null refs or missing panels
- Campus zone visual state changes when career level threshold is crossed
- Daily challenge streak increments and resets correctly across simulated day boundaries
- Museum trophy count matches championship win count in save data

### Not In Scope for Stage 3
- Voiced dialogue or audio narration (Stage 4 covers audio hooks only)
- Real photography or video assets
- Rival relationship arc system (Stage 8)
- Coach relationship system (Stage 8)
- Live calendar events (Stage 8)

---

## Stage 4 — Audio Pass (Weeks 13–16)

### Goals
Establish the full audio landscape of RunCyra using placeholder-quality generated tones replaced by final audio-category placeholders, with all hooks, triggers, and mixing logic production-complete. Real audio assets arrive in Stage 6; this stage ensures nothing breaks when they are dropped in.

### Key Deliverables

#### Race Audio
- [ ] Start pistol: single-shot transient, panned center, triggers on `RaceEvents.RaceStarted`
- [ ] Crowd bed: looping ambient crowd roar, volume ducked during start sequence, rises on finish
- [ ] Footstep audio: stride-linked footstep trigger fires on foot-strike VFX event for player athlete
- [ ] Breathing fatigue: breath cycle audio layer cross-fades in as athlete fatigue rises above 0.6
- [ ] Weather audio: rain loop, wind loop, each tied to active weather preset

#### Presentation Audio
- [ ] Announcer sting hooks: short musical sting on finish, PR, DQ, and round-advancement events
- [ ] Dynamic crowd rise: crowd volume and pitch automation curve triggered by final 50m of sprint
- [ ] Dynamic crowd hush: crowd fades on false start, DQ announcement, and weather delay
- [ ] Heartbeat focus mode: low-frequency pulse plays during rhythm mechanic active window

#### Menu and Overlay Audio
- [ ] Menu UI sound palette: tap, swipe, confirm, cancel, error — all distinct, non-annoying at repeated use
- [ ] Shop ambience: light background bed distinct from campus hub
- [ ] Museum ambience: reverberant, quieter, different character from shop
- [ ] Lab ambience: clinical, sparse, distinct from other overlays
- [ ] Recovery ambience: calm, gentle, supports slow UI interactions

### Success Criteria
- All `RaceEvents` audio hooks fire without null refs when audio assets are null (graceful fallback)
- Audio mixer snapshot transitions between race, replay, hub, and overlay states without audible pops
- Footstep trigger fires within 1 frame of foot-strike VFX on a 60 FPS device
- Crowd rise/hush automation verified by scrubbing a 100m replay from start to finish

### Not In Scope for Stage 4
- Final real audio files (Stage 6)
- Music composition or soundtrack
- Voiceover or announcer speech (live content consideration, Stage 8)
- Haptic feedback (separate mobile feature)

---

## Stage 5 — Mobile Build Pass (Weeks 17–20)

### Goals
Ensure RunCyra runs at its performance budget on the full range of target devices. No gameplay feature work. The output of this stage is a build that passes all performance checklist items on a low-mid tier Android device and a current-gen iPhone simultaneously.

### Key Deliverables

#### Layout Validation
- [ ] iOS layout validated at 375×667 (iPhone SE), 390×844 (iPhone 14), 430×932 (iPhone Pro Max) — no clipped text, no overlapping tap targets
- [ ] Android layout validated at 360×640, 412×915, 1080×2400 — same checklist
- [ ] Notch and Dynamic Island safe areas applied to all overlays and HUD elements

#### Memory and GC
- [ ] Memory profiling snapshot taken before and after race scene load; delta documented
- [ ] GC allocation audit: zero GC.Alloc per frame during active race loop (verified with Unity Profiler GC track)
- [ ] Known allocation sources documented and deferred to object pools or eliminated

#### Rendering Budget
- [ ] Draw call count at finish line moment: ≤ 120 (balanced preset), ≤ 200 (high preset)
- [ ] Shader variant count audited after build: excess variants stripped via Graphics Settings
- [ ] Crowd density fallback implemented: crowdDensity parameter reduces card count on weak devices, tested at 0.25 / 0.5 / 0.75 / 1.0

#### Scene Load Targets
- [ ] Campus hub scene loads in < 2.5 seconds on a mid-tier Android device (cold load)
- [ ] Stadium scene loads in < 1.8 seconds on the same device
- [ ] Additive load of weather prefabs does not spike frame time above 16ms

#### Texture Budget
- [ ] Total texture memory < 180 MB on balanced preset, < 320 MB on high preset (verified via Memory Profiler)
- [ ] All textures have platform-specific compression overrides set (ASTC for iOS, ETC2 for Android)
- [ ] No uncompressed textures remain in any build

#### Frame Rate
- [ ] 30 FPS sustained over a full 400m race on a low-mid tier device (Application.targetFrameRate = 30, vsync off)
- [ ] 60 FPS optional high preset: verified on current-gen iPhone only, not a requirement for all devices
- [ ] Adaptive quality system implemented: drops shadow distance and crowd density if frame time exceeds budget for 3 consecutive seconds

#### Particle Systems
- [ ] Active particle system count ≤ 12 simultaneously in worst-case weather + confetti scenario
- [ ] Particle systems pooled: no instantiation during race loop

### Success Criteria
- Balanced preset build passes all draw call, texture, and frame rate checks on a Samsung Galaxy A-series device
- High preset build sustains 60 FPS for a full 100m race on iPhone 15 Pro
- Zero GC.Alloc per frame during race loop confirmed in Unity Profiler

### Not In Scope for Stage 5
- New visual effects
- Real asset replacement (Stage 6)
- Localization
- Monetization integration

---

## Stage 6 — Real Asset Replacement (Weeks 21–28)

### Goals
Replace every placeholder asset with final production-quality assets. This is the longest stage and the most dependency-heavy. Art and audio pipelines must deliver assets in a defined batch order so integration can proceed without blocking.

### Key Deliverables

#### Athlete Model
- [ ] Rigged humanoid athlete mesh replaces placeholder capsule/proxy geometry
- [ ] Rig includes full body, fingers, and facial bones (facial for future expression pass)
- [ ] Skinning verified at all keyframe poses: no mesh interpenetration at drive angle, hurdle clearance, or finish lean
- [ ] LOD0 / LOD1 / LOD2 chain set up; LOD1 used at pack-race camera distance

#### Animation
- [ ] Mocap run cycle: full stride loop, 8 m/s base speed, layer-blended for speed variation
- [ ] Mocap sprint finish: lean and dip at finish line, blends from run cycle
- [ ] Mocap block start: "on your marks" settle, "set" rise, drive phase exit
- [ ] Mocap idle: standing breathe loop for hub and pre-race
- [ ] Victory pose: raised arms, appropriate for championship win
- [ ] Defeat/also-ran pose: hands on knees or composed walk-off

#### Track and Venue Textures
- [ ] Real tartan track texture set (albedo, normal, roughness) at 2048×2048
- [ ] Real concrete texture set (apron, infield, tunnel) at 2048×2048
- [ ] Real glass texture (scoreboard backing) at 1024×1024
- [ ] Real metal texture (hurdle frame, starting block) at 1024×1024

#### Skyboxes
- [ ] Clear day skybox (high sun)
- [ ] Overcast skybox
- [ ] Golden hour skybox (evening championship feel)
- [ ] Night with floodlights skybox (light pollution glow on horizon)

#### Crowd Cards
- [ ] Real crowd billboard cards: seated, standing, clapping — at least 4 pose variants
- [ ] Cards atlased for draw call efficiency
- [ ] Color variation applied per region to avoid tiling artifact

#### Particle Prefabs
- [ ] Rain particle: correct drop scale, velocity, splat on surface
- [ ] Confetti particle: celebration burst at finish line, looping shower variant
- [ ] Heat haze particle: distortion shader effect for warm weather
- [ ] Cold breath particle: exhale puff at start on cold weather preset

#### Audio Assets
- [ ] Real start pistol .wav (single shot, 44.1kHz, normalized)
- [ ] Real crowd bed loop (4-bar seamless loop, mixed for layering)
- [ ] Real footstep set (track spike, minimum 4 variants per foot)
- [ ] Real breathing audio (calm, moderate effort, high effort — 3 states)
- [ ] Real rain loop and wind loop
- [ ] Real UI sound palette (tap, swipe, confirm, cancel, error)
- [ ] Real ambience beds (shop, museum, lab, recovery — 4 distinct 30-second loops)

### Success Criteria
- Rigged athlete renders at LOD0 with all mocap animations playing without visual artifacts
- All texture sets load within the Stage 5 texture budget
- Real audio assets drop into existing audio hook slots without mixer configuration changes
- Crowd cards visible and readable at stadium far-camera distance without aliasing

### Not In Scope for Stage 6
- New gameplay mechanics
- Localization
- Monetization integration
- Live content

---

## Stage 7 — Commercialization Polish (Weeks 29–32)

### Goals
Prepare RunCyra for public release. This stage produces store-ready marketing assets, validates accessibility, wires localization, reviews monetization surfaces, and produces the beta test plan.

### Key Deliverables

#### Store Screenshots
- [ ] 10 hero screenshots captured at 1290×2796 (iPhone 15 Pro Max) and 1080×1920 (Android)
- [ ] Shot 1: Race start — 8 athletes in blocks, stadium packed, dramatic angle
- [ ] Shot 2: Sprint finish — lean at line, crowd blur, time frozen on HUD
- [ ] Shot 3: Hurdle clearance — mid-air moment
- [ ] Shot 4: Campus hub — all zones visible, progression indicators shown
- [ ] Shot 5: Museum — trophy case full, PR wall populated
- [ ] Shot 6: Shop overlay — equipment on pedestal with rarity glow
- [ ] Shot 7: Contract signing — sponsor card moment
- [ ] Shot 8: Replay ghost PB — two silhouettes, HUD delta
- [ ] Shot 9: Championship final — world-tier stadium, night with floodlights
- [ ] Shot 10: Career summary — season stats card

#### Launch Trailer Moments
- [ ] Shot list produced for 30-second launch trailer
- [ ] 5 key gameplay moments identified and reproducible on demand for capture
- [ ] Trailer cut delivered as reference (internal use), final cut handled by marketing

#### Accessibility Options
- [ ] Timing window assist: three preset sizes (tight / standard / wide) for rhythm bar hit window
- [ ] Auto-rhythm assist: optional toggle that maintains rhythm automatically for players who cannot engage the mechanic
- [ ] Text size option: body text +2px and +4px offsets available
- [ ] Reduce motion option: disables camera shake and vignette pulse

#### Localization Hooks
- [ ] All player-visible strings routed through `LocalizationManager.Get(key)`
- [ ] No hardcoded English strings in any UI component
- [ ] Localization spreadsheet export generated (keys + English values, ready for translation vendor)
- [ ] Two placeholder locales (French, Japanese) smoke-tested to confirm layout holds

#### AdMob Integration Review
- [ ] Rewarded ad placement points identified and documented (continue after DQ, double XP offer)
- [ ] Ad frequency cap configured (no more than 1 rewarded per 3 races)
- [ ] Ad placement confirmed non-intrusive: no ad during race or replay

#### IAP Surface Points
- [ ] Entry points for currency pack IAP documented and implemented at shop and stadium gate
- [ ] IAP receipt validation flow confirmed working with Flutter bridge
- [ ] No paywalls on core race disciplines or career progression

#### Beta Testing Plan
- [ ] Internal alpha: 5-device matrix covering iOS low/mid/high, Android low/mid
- [ ] TestFlight invite list of 50 external testers
- [ ] Feedback form template with bug report, performance report, and fun rating sections
- [ ] Issue triage SLA defined: P0 (crash) 24h, P1 (progression block) 72h, P2 (cosmetic) next sprint

### Success Criteria
- All 10 hero screenshots captured at correct resolution with no UI debug elements visible
- Localization export contains 100% of UI string keys with no missing entries
- AdMob rewarded ad completes without crashing on iOS and Android in test mode
- Beta plan reviewed and approved by stakeholders before TestFlight invite goes out

### Not In Scope for Stage 7
- Live content infrastructure (Stage 8)
- Final audio master (delivered in Stage 6)
- New gameplay features

---

## Stage 8 — Live Content Infrastructure (Post-Launch)

### Goals
Establish the systems that keep RunCyra engaging beyond the initial content. Post-launch content must be deliverable without a full app update wherever possible, using the existing ScriptableObject catalog and Flutter bridge as the data layer.

### Key Deliverables

#### Live Calendar Events
- [ ] Server-driven event calendar: event ID, start/end timestamp, discipline, reward table
- [ ] Client polls calendar on hub open (with 4-hour cache) and displays active events
- [ ] Event card UI in hub inbox with countdown timer and prize preview

#### Championship Defense Storytelling
- [ ] Defending champion status tracked in save: title, year, discipline
- [ ] Pre-race narrative beat when defending a championship: rival's quote card, crowd expectation indicator
- [ ] Post-race outcome: retained title vs. lost title — distinct narrative panels

#### Rivalry Arc System
- [ ] Rival relationship value tracks per opponent (–100 intense rival to +100 friendly rival)
- [ ] Rivalry level gates specific pre-race taunts and post-race reactions
- [ ] Rival progression arc: first meeting → established rivalry → climax meet → resolution beat
- [ ] Rivalry summary card in museum

#### Coach Relationship System
- [ ] Coach relationship value tracks per coach NPC
- [ ] Coach offers training advice tied to relationship level (generic at low, specific at high)
- [ ] Coach unlock progression: new coaches available at career milestone thresholds
- [ ] Coach dialogue system: 3-line conversations at hub visit, context-aware to recent race result

#### Sponsor Relationship Arcs
- [ ] Sponsor relationship value tracks per active sponsor contract
- [ ] Milestone bonuses trigger at relationship thresholds (mid-contract bonus, renewal offer)
- [ ] Sponsor relationship arc: signed → active → milestone → renewal or expiry
- [ ] Expired sponsors may return with a better offer at world-tier career phase

#### Seasonal Cosmetics
- [ ] Seasonal kit colorway released per content season (spring, summer, championship, winter)
- [ ] Seasonal cosmetics time-gated: available during season, collectible thereafter
- [ ] Cosmetic catalog supports remote append: new items added without client update

#### Long-Term Content Pipeline
- [ ] Content creation guide: how to author a new discipline, meet, opponent, or equipment item using ScriptableObject templates
- [ ] QA checklist for new live content before server publish
- [ ] Rollback plan: ability to deactivate a live event or content item server-side within 15 minutes
- [ ] Analytics events defined for all live content interactions (event_start, event_complete, event_abandon)

### Success Criteria
- Live calendar event appears in hub within 5 minutes of server publish
- Rival relationship value persists correctly across save/load and app restarts
- Seasonal cosmetic kit applies to athlete correctly and is removed from the shop after season end
- Content creation guide used successfully by a new team member to author a test event end-to-end

### Not In Scope for Stage 8
- Multiplayer or real-time competition
- User-generated content
- Social graph or friend systems
- Platform-native leaderboard integration (handled via Flutter bridge at launch)

---

*Roadmap last updated: 2026-05-20. Items 901–1000 of the RunCyra upgrade plan.*
