using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// Equipment stat bonus system.
    ///
    /// Equipment categories:
    ///   Spikes      – primary race footwear (speed, reaction)
    ///   TrainingShoe– for practice sessions (endurance, injury protection)
    ///   Kit         – uniform (aerodynamics, mental boost)
    ///   Blocks      – starting blocks (reaction time, launch power)
    ///   Compression – compression gear (endurance, fatigue recovery)
    ///   Nutrition   – supplement stack (endurance, strength)
    ///   Wearable    – smart watch / sensor (technique feedback bonus)
    ///
    /// Stat effects:
    ///   speedMult       – multiplier on top speed (e.g. 1.02 = +2%)
    ///   enduranceMult   – multiplier on endurance
    ///   reactionBonus   – subtract from reaction time (seconds, e.g. -0.003)
    ///   strengthMult    – multiplier on power output
    ///   injuryProtect   – reduces injury risk roll (e.g. 0.1 = -10% risk)
    ///   mentalBonus     – reduces pressure events triggering form breakdown
    ///   xpMult          – experience gain multiplier (sponsor-grade gear gives XP bonus)
    ///
    /// Rarity tiers:
    ///   Common (grey)    — small bonuses, widely available
    ///   Rare (blue)      — moderate bonuses, unlock via meets
    ///   Epic (purple)    — strong bonuses, sponsor rewards
    ///   Championship (gold) — elite stats, world-tier only
    /// </summary>
    public class EquipmentStatService
    {
        [Serializable]
        public class EquipmentItem
        {
            public string id;
            public string displayName;
            public string category;     // "Spikes","TrainingShoe","Kit","Blocks","Compression","Nutrition","Wearable","Avatar"
            public string rarity;       // "common","rare","epic","championship"
            public string description;
            public int    unlockPrestige;
            public int    cost;

            // Discipline targeting: empty = all-round (always applies). A specific
            // event id (e.g. "javelin","long_jump","110m_hurdles") means the bonuses
            // only count when competing in THAT discipline — this is the
            // "specialised gear that helps a specific event" the store sells.
            public string discipline = "";

            // For category "Avatar": the Resources/Models/<assetKey> body the athlete
            // is rendered with when this item is equipped (ties into the skinned-body
            // asset pipeline). Ignored for non-avatar items.
            public string assetKey = "";

            // ── Šatník (vyměnitelné oblečení) ─────────────────────────────────
            // Wardrobe items are worn ON the shared athlete body instead of
            // replacing it: slot is exclusive (one singlet, one pair of shorts…),
            // meshKey points at Resources/Models/Athlete/<meshKey> and textureKey
            // at Resources/Textures/AthleteKit/<textureKey>. setId groups a kit so
            // wearing the whole thing pays a set bonus. Empty slot = not apparel.
            public string slot = "";
            public string meshKey = "";
            public string textureKey = "";
            public string setId = "";
            public string accentColorHex = "";

            public bool IsWardrobe => !string.IsNullOrEmpty(slot);

            // Stat bonuses
            public float speedMult       = 1f;
            public float enduranceMult   = 1f;
            public float reactionBonus   = 0f;    // negative = faster reaction
            public float strengthMult    = 1f;
            public float injuryProtect   = 0f;
            public float mentalBonus     = 0f;
            public float xpMult          = 1f;
        }

        // ── Catalog ───────────────────────────────────────────────────────────────
        private static List<EquipmentItem> _catalog;

        public static IReadOnlyList<EquipmentItem> Catalog
        {
            get { _catalog ??= BuildCatalog(); return _catalog; }
        }

        private static List<EquipmentItem> BuildCatalog()
        {
            var catalog = BuildBaseCatalog();
            // Šatník se generuje z blender_athlete/kit_catalog.py — jeden zdroj
            // pravdy pro geometrii, textury i herní bonusy.
            foreach (var item in AthleteWardrobeCatalog.Items) catalog.Add(item);
            return catalog;
        }

        private static List<EquipmentItem> BuildBaseCatalog() => new()
        {
            // ── Spikes ────────────────────────────────────────────────────────────
            new EquipmentItem { id="spikes_01", displayName="Club Sprint Spike", category="Spikes", rarity="common",
                description="Basic club-level sprint spikes. Gets the job done.",
                unlockPrestige=0, cost=80,
                speedMult=1.005f, reactionBonus=-0.002f },

            new EquipmentItem { id="spikes_02", displayName="ProTrack Elite", category="Spikes", rarity="rare",
                description="Responsive carbon plate, 6-pin configuration.",
                unlockPrestige=10, cost=220,
                speedMult=1.012f, reactionBonus=-0.004f, injuryProtect=0.02f },

            new EquipmentItem { id="spikes_03", displayName="Vortex Carbon X", category="Spikes", rarity="epic",
                description="Full carbon fibre plate. Approved for World Athletics events.",
                unlockPrestige=30, cost=480,
                speedMult=1.022f, reactionBonus=-0.007f, injuryProtect=0.05f, mentalBonus=0.05f },

            new EquipmentItem { id="spikes_04", displayName="ChampionBlade Pro", category="Spikes", rarity="championship",
                description="Custom-moulded diamond league spec. Reserved for champions.",
                unlockPrestige=70, cost=0,   // sponsor-only
                speedMult=1.035f, reactionBonus=-0.012f, injuryProtect=0.08f, mentalBonus=0.10f, xpMult=1.05f },

            new EquipmentItem { id="spikes_hermes", displayName="Hermes Winged Spikes", category="Spikes", rarity="legendary",
                description="Legendary spikes featuring procedurally animated wings on the heels. Imbued with speed.",
                unlockPrestige=60, cost=1800,
                speedMult=1.06f, reactionBonus=-0.010f, strengthMult=1.04f },

            new EquipmentItem { id="spikes_dragon", displayName="Dragon Fire Spikes", category="Spikes", rarity="legendary",
                description="Legendární dračí tretry s ohnivými šupinami a drápy. Maximální trakce a výbušnost.",
                unlockPrestige=99, cost=2500,
                speedMult=1.07f, reactionBonus=-0.015f, strengthMult=1.05f, injuryProtect=0.10f },

            new EquipmentItem { id="spikes_valkyrie", displayName="Valkyrie Winged Spikes", category="Spikes", rarity="legendary",
                description="Legendární stříbrné tretry s pozlacenými křídly severských válečníků.",
                unlockPrestige=92, cost=2200,
                speedMult=1.065f, reactionBonus=-0.012f, enduranceMult=1.05f, mentalBonus=0.08f },

            // ── Blocks ────────────────────────────────────────────────────────────
            new EquipmentItem { id="blocks_01", displayName="Standard Start Block", category="Blocks", rarity="common",
                description="Regulation aluminium starting block.",
                unlockPrestige=0, cost=0,
                reactionBonus=-0.001f },

            new EquipmentItem { id="blocks_02", displayName="ReactorPro Block", category="Blocks", rarity="rare",
                description="Pressure-sensitive pad gives optimal push angle.",
                unlockPrestige=15, cost=350,
                reactionBonus=-0.006f, speedMult=1.005f },

            new EquipmentItem { id="blocks_03", displayName="SmartBlock X1", category="Blocks", rarity="epic",
                description="Biometric feedback block used by world champions.",
                unlockPrestige=50, cost=1200,
                reactionBonus=-0.010f, speedMult=1.008f, mentalBonus=0.08f, xpMult=1.08f },

            new EquipmentItem { id="blocks_steam", displayName="Steampunk Start Blocks", category="Blocks", rarity="epic",
                description="Brass and copper starting blocks with mechanical gear decorations.",
                unlockPrestige=35, cost=700,
                speedMult=1.02f, strengthMult=1.04f },

            // ── Hurdles ───────────────────────────────────────────────────────────
            new EquipmentItem { id="hurdles_neon", displayName="Cyber Neon Hurdle", category="Hurdles", rarity="epic",
                description="Sleek neon hurdles with a cyan glowing light bar.",
                unlockPrestige=20, cost=450 },

            new EquipmentItem { id="hurdles_steam", displayName="Steampunk Hurdle", category="Hurdles", rarity="epic",
                description="Hurdles crafted from copper legs and gear mechanism joints.",
                unlockPrestige=22, cost=400 },

            new EquipmentItem { id="hurdles_gold", displayName="Golden Hurdle", category="Hurdles", rarity="legendary",
                description="Pure gold track hurdle for ultimate champion style.",
                unlockPrestige=50, cost=900 },

            // ── Implements ────────────────────────────────────────────────────────
            new EquipmentItem { id="javelin_neon", displayName="Cyber Neon Javelin", category="Implements", rarity="epic",
                description="Futuristic javelin with glowing cyan light strips.",
                unlockPrestige=20, cost=450, discipline="Javelin",
                strengthMult=1.03f, speedMult=1.01f },

            new EquipmentItem { id="javelin_steam", displayName="Steampunk Javelin", category="Implements", rarity="epic",
                description="Handcrafted copper javelin with custom brass gears.",
                unlockPrestige=22, cost=400, discipline="Javelin",
                strengthMult=1.04f },

            new EquipmentItem { id="javelin_gold", displayName="Golden Javelin", category="Implements", rarity="legendary",
                description="Pure gold javelin with a sparkling gold trails.",
                unlockPrestige=50, cost=900, discipline="Javelin",
                strengthMult=1.06f, speedMult=1.02f },

            new EquipmentItem { id="discus_neon", displayName="Neon Tron Discus", category="Implements", rarity="epic",
                description="Flat aerodynamic discus with glowing neon core.",
                unlockPrestige=20, cost=420, discipline="Discus",
                strengthMult=1.03f, mentalBonus=0.03f },

            new EquipmentItem { id="discus_steam", displayName="Steampunk Saw Discus", category="Implements", rarity="epic",
                description="Discus stylized as a heavy brass mechanical gear.",
                unlockPrestige=22, cost=380, discipline="Discus",
                strengthMult=1.05f },

            new EquipmentItem { id="discus_gold", displayName="Golden Sun Discus", category="Implements", rarity="legendary",
                description="Brilliant solid gold discus with sun engravings.",
                unlockPrestige=50, cost=850, discipline="Discus",
                strengthMult=1.06f, mentalBonus=0.06f },

            new EquipmentItem { id="shot_neon", displayName="Plasma Core Shot", category="Implements", rarity="epic",
                description="Shot put with a glowing cyan plasma core.",
                unlockPrestige=20, cost=350, discipline="Shot Put",
                strengthMult=1.04f },

            new EquipmentItem { id="shot_steam", displayName="Steampunk Rivet Shot", category="Implements", rarity="epic",
                description="Nýtovaná copper sphere with exposed gear detailing.",
                unlockPrestige=22, cost=320, discipline="Shot Put",
                strengthMult=1.05f },

            new EquipmentItem { id="shot_gold", displayName="Golden Nugget Shot", category="Implements", rarity="legendary",
                description="Solid block of gold polished into a throwing sphere.",
                unlockPrestige=50, cost=800, discipline="Shot Put",
                strengthMult=1.07f, mentalBonus=0.03f },

            new EquipmentItem { id="baton_neon", displayName="Cyber Laser Baton", category="Implements", rarity="epic",
                description="Holographic glass relay baton with pulsing cyan glow.",
                unlockPrestige=20, cost=300,
                speedMult=1.015f },

            new EquipmentItem { id="baton_steam", displayName="Steampunk Valve Baton", category="Implements", rarity="epic",
                description="Copper pipe relay baton with small brass valves.",
                unlockPrestige=22, cost=280,
                speedMult=1.01f, strengthMult=1.02f },

            new EquipmentItem { id="baton_gold", displayName="Golden Royal Baton", category="Implements", rarity="legendary",
                description="Scepter-styled gold baton for elite relay teams.",
                unlockPrestige=50, cost=700,
                speedMult=1.02f, mentalBonus=0.05f },

            new EquipmentItem { id="pole_neon", displayName="Laser Neon Pole", category="Implements", rarity="epic",
                description="Flexible glowing neon pole vaulting pole.",
                unlockPrestige=30, cost=550, discipline="Pole Vault",
                strengthMult=1.04f, speedMult=1.01f },

            new EquipmentItem { id="pole_steam", displayName="Steampunk Piston Pole", category="Implements", rarity="epic",
                description="Telescopic brass pole with mechanical piston aesthetics.",
                unlockPrestige=32, cost=500, discipline="Pole Vault",
                strengthMult=1.05f },

            new EquipmentItem { id="pole_gold", displayName="Royal Golden Pole", category="Implements", rarity="legendary",
                description="Luxurious solid gold pole vaulting pole.",
                unlockPrestige=50, cost=1100, discipline="Pole Vault",
                strengthMult=1.06f, speedMult=1.02f, mentalBonus=0.08f },

            new EquipmentItem { id="pole_celestial", displayName="Celestial Gravity Inverter Pole", category="Implements", rarity="legendary",
                description="Ultra-high flex carbon vaulting pole with starlight energy helix creating micro-gravity lift.",
                unlockPrestige=75, cost=2100, discipline="Pole Vault",
                strengthMult=1.12f, speedMult=1.05f, mentalBonus=0.10f },

            // ── Newly Added Advanced Master Implements & Blocks ───────────────────
            new EquipmentItem { id="discus_nordic", displayName="Nordic Steel-Rim Practice Discus", category="Implements", rarity="common",
                description="Regulation steel-rimmed wooden discus for balanced rotation.",
                unlockPrestige=2, cost=120, discipline="Discus",
                strengthMult=1.02f },

            new EquipmentItem { id="discus_quantum", displayName="Quantum Nebula Anti-Gravity Discus", category="Implements", rarity="legendary",
                description="Titanium aerofoil discus with floating orbital gyro rings for maximum aerodynamic glide.",
                unlockPrestige=80, cost=1800, discipline="Discus",
                strengthMult=1.10f, speedMult=1.04f, mentalBonus=0.08f },

            new EquipmentItem { id="javelin_nemeth", displayName="Nemeth Carbon-Weave Flex 6.8 Javelin", category="Implements", rarity="rare",
                description="World-class composite javelin with sharp steel head and micro-cord grip for piercing distance.",
                unlockPrestige=15, cost=420, discipline="Javelin",
                strengthMult=1.06f, speedMult=1.03f },

            new EquipmentItem { id="javelin_solar", displayName="Solar Supernova Plasma Javelin", category="Implements", rarity="legendary",
                description="Mythic javelin with crystalline solar blade and magnetic plasma coils leaving a blazing comet trail.",
                unlockPrestige=85, cost=2200, discipline="Javelin",
                strengthMult=1.14f, speedMult=1.06f, mentalBonus=0.10f },

            new EquipmentItem { id="blocks_quantum", displayName="Quantum Warp Starting Blocks", category="Blocks", rarity="legendary",
                description="Magnetic warp-drive starting blocks with dynamic kinetic force-plates for explosive launch.",
                unlockPrestige=70, cost=1600,
                reactionBonus=-0.018f, speedMult=1.045f, strengthMult=1.04f },

            new EquipmentItem { id="shot_brass", displayName="Polanik Turned Brass Olympic Shot", category="Implements", rarity="rare",
                description="Mirror-turned solid brass shot put engineered for high momentum release.",
                unlockPrestige=12, cost=360, discipline="Shot Put",
                strengthMult=1.06f },

            new EquipmentItem { id="shot_void", displayName="Void Singularity Dark-Matter Shot", category="Implements", rarity="legendary",
                description="Superdense dark matter sphere with event-horizon gravity containment rings.",
                unlockPrestige=82, cost=1900, discipline="Shot Put",
                strengthMult=1.12f, mentalBonus=0.08f },

            new EquipmentItem { id="podium_neon", displayName="Holo Neon Podium", category="Implements", rarity="epic",
                description="Cyber victory stand with glowing cyan edge panels.",
                unlockPrestige=30, cost=800,
                xpMult=1.05f },

            new EquipmentItem { id="podium_steam", displayName="Steampunk Gear Podium", category="Implements", rarity="epic",
                description="Victory stand built from gears and brass panels.",
                unlockPrestige=32, cost=750,
                xpMult=1.04f, mentalBonus=0.04f },

            new EquipmentItem { id="podium_gold", displayName="Royal Gold Podium", category="Implements", rarity="legendary",
                description="White marble and gold podium fit for champions.",
                unlockPrestige=55, cost=1500,
                xpMult=1.10f },

            new EquipmentItem { id="drone_neon", displayName="Cyber Broadcast Drone", category="Implements", rarity="epic",
                description="Glowing cyan flying drone for track-side coverage.",
                unlockPrestige=25, cost=600,
                xpMult=1.05f },

            new EquipmentItem { id="drone_steam", displayName="Steampunk Clockwork Drone", category="Implements", rarity="epic",
                description="Exposed brass gears drive this mechanical flying drone.",
                unlockPrestige=28, cost=550,
                xpMult=1.04f, mentalBonus=0.02f },

            new EquipmentItem { id="drone_gold", displayName="Golden Royal Drone", category="Implements", rarity="legendary",
                description="Gilded media drone filming the championship race.",
                unlockPrestige=60, cost=1200,
                xpMult=1.10f },

            // ── Running Shoes (Cenově dostupnější tréninková a vytrvalostní obuv) ────
            new EquipmentItem { id="shoes_mint", displayName="Mint Foam Trainer", category="TrainingShoe", rarity="common",
                description="Lehké a pohodlné tréninkové boty s měkkou mint pěnou. Skvělé pro začínající atlety.",
                unlockPrestige=0, cost=80,
                enduranceMult=1.010f, injuryProtect=0.02f },

            new EquipmentItem { id="shoes_white", displayName="White Aeroflow Road Runner", category="TrainingShoe", rarity="common",
                description="Čistě bílé běžecké boty s prodyšným svrškem a neutrální mezipodešví.",
                unlockPrestige=2, cost=120,
                enduranceMult=1.015f, speedMult=1.002f, injuryProtect=0.03f },

            new EquipmentItem { id="shoes_yellow", displayName="HyperVolt Tempo Trainer", category="TrainingShoe", rarity="rare",
                description="Dynamické žluté tréninkové boty se skvělou energetickou návratností pro rychlé tempo běhy.",
                unlockPrestige=10, cost=250,
                enduranceMult=1.025f, speedMult=1.006f, injuryProtect=0.04f },

            new EquipmentItem { id="shoes_black", displayName="Carbon Phantom Distance Shoe", category="TrainingShoe", rarity="rare",
                description="Tmavé silniční boty s vnitřním nylonovým plátem pro dlouhé tréninky a tempo běh.",
                unlockPrestige=15, cost=320,
                enduranceMult=1.030f, speedMult=1.008f, injuryProtect=0.05f },

            new EquipmentItem { id="shoes_blue", displayName="AeroSprint Road Flat", category="TrainingShoe", rarity="epic",
                description="Prémiová závodní silniční obuv s ultra-lehkou pěnou a špičkovou stabilitou.",
                unlockPrestige=25, cost=480,
                enduranceMult=1.040f, speedMult=1.014f, injuryProtect=0.06f, xpMult=1.03f },

            new EquipmentItem { id="shoes_red", displayName="Velocity Max Super-Shoe", category="TrainingShoe", rarity="epic",
                description="Špičková maratonská a distanční bota s tlustou vrstvou PEBA pěny a prohnutým karbonovým plátem.",
                unlockPrestige=35, cost=650,
                enduranceMult=1.055f, speedMult=1.020f, injuryProtect=0.08f, xpMult=1.05f },

            // ── Disciplinárně specializované závodní tretry (Dražší se silnými staty) ──
            new EquipmentItem { id="spikes_sprint_nitro", displayName="Nitro Sprint Carbon Spike", category="Spikes", rarity="rare",
                description="Agresivní sprintové tretry s tuhým karbonovým plátem pro 100m, 200m a překážky.",
                unlockPrestige=12, cost=450, discipline="100m",
                speedMult=1.025f, reactionBonus=-0.008f, strengthMult=1.02f },

            new EquipmentItem { id="spikes_sprint_apex", displayName="Apex Titanium Sprint Plate", category="Spikes", rarity="epic",
                description="Špičkové sprintové tretry z 3D tištěného titanu s 8 hřeby pro maximální přenos síly a akceleraci.",
                unlockPrestige=35, cost=850, discipline="100m",
                speedMult=1.042f, reactionBonus=-0.012f, strengthMult=1.04f, xpMult=1.04f },

            new EquipmentItem { id="spikes_jump_boardpro", displayName="BoardPro Long Jump Spike", category="Spikes", rarity="rare",
                description="Zesílená pata a tuhá přední část optimalizovaná pro rozběh a razantní odraz z prkna.",
                unlockPrestige=14, cost=420, discipline="Long Jump",
                speedMult=1.018f, strengthMult=1.035f, injuryProtect=0.05f },

            new EquipmentItem { id="spikes_jump_tripleblade", displayName="TripleBlade Triple Jump Spike", category="Spikes", rarity="epic",
                description="Extrémně stabilní tretry navržené zvládat enormní síly při náskoku, kroku i skoku do dálky.",
                unlockPrestige=30, cost=780, discipline="Triple Jump",
                speedMult=1.022f, strengthMult=1.050f, injuryProtect=0.08f },

            new EquipmentItem { id="spikes_highjump_flite", displayName="AeroFlite High Jump Spike", category="Spikes", rarity="epic",
                description="Specializované výškařské tretry s hřeby na patě i špičce pro nekompromisní rotaci a vertikální odraz.",
                unlockPrestige=32, cost=820, discipline="High Jump",
                speedMult=1.015f, strengthMult=1.055f, injuryProtect=0.06f },

            new EquipmentItem { id="spikes_polevault_sky", displayName="SkyReach Pole Vault Spike", category="Spikes", rarity="epic",
                description="Pevné tyčkařské tretry s vysokou boční stabilitou při zapíchnutí tyče a maximálním rozběhu.",
                unlockPrestige=34, cost=890, discipline="Pole Vault",
                speedMult=1.020f, strengthMult=1.060f, mentalBonus=0.06f },

            new EquipmentItem { id="shoes_throw_spinpro", displayName="SpinPro Ring Throwing Shoe", category="TrainingShoe", rarity="rare",
                description="Hladká vrhačská podrážka s pivot pointem pro rychlou rotaci v kruhu při vrhu koulí i diskem.",
                unlockPrestige=15, cost=380, discipline="Shot Put",
                strengthMult=1.045f, injuryProtect=0.04f },

            new EquipmentItem { id="shoes_throw_discusmax", displayName="DiscusMax Ring Master", category="TrainingShoe", rarity="epic",
                description="Elitní bota pro diskaře s přesnou trakcí okrajů a minimálním třením středové osy.",
                unlockPrestige=30, cost=720, discipline="Discus",
                strengthMult=1.060f, mentalBonus=0.05f },

            new EquipmentItem { id="spikes_javelin_spearforce", displayName="SpearForce Javelin Boot Spike", category="Spikes", rarity="epic",
                description="Vysoká kotníková oštěpařská tretra s ocelovými hřeby vpředu i vzadu pro brutální zablokování nohy při odhodu.",
                unlockPrestige=36, cost=860, discipline="Javelin",
                speedMult=1.018f, strengthMult=1.065f, injuryProtect=0.07f },

            // ── Dresy rozdělené na Rarity (Common, Rare, Epic, Legendary) ────────
            // COMMON DRESY (Základní, dostupné)
            new EquipmentItem { id="kit_white_basic", displayName="Club White Singlet", category="Kit", rarity="common",
                description="Jednoduchý bílý atletický dres ze standardního prodyšného polyesteru.",
                unlockPrestige=0, cost=50,
                speedMult=1.002f },

            new EquipmentItem { id="kit_obsidian_elite", displayName="Obsidian Elite Singlet", category="Kit", rarity="common",
                description="Tmavý profesionální dres z černého technického mikrovlákna s jemným diagonálním vzorem.",
                unlockPrestige=2, cost=80,
                speedMult=1.004f },

            new EquipmentItem { id="kit_graphite", displayName="Graphite Carbon Singlet", category="Kit", rarity="common",
                description="Minimalistický grafitově šedý dres s elastickými lemy.",
                unlockPrestige=4, cost=90,
                speedMult=1.005f },

            // RARE DRESY (Kvalitní závodní)
            new EquipmentItem { id="kit_white_crimson", displayName="White Crimson Aero Singlet", category="Kit", rarity="rare",
                description="Bílý dres s dynamickým červeným gradientem a zádovým pruhem.",
                unlockPrestige=10, cost=280,
                speedMult=1.012f, enduranceMult=1.008f },

            new EquipmentItem { id="kit_electric_blue", displayName="Electric Blue Speed Singlet", category="Kit", rarity="rare",
                description="Sytě modrý dres se třemi bílými rychlostními pruhy a zpevněným dekoltem.",
                unlockPrestige=12, cost=310,
                speedMult=1.014f, enduranceMult=1.010f },

            new EquipmentItem { id="kit_velocity_red", displayName="Velocity Red Racing Singlet", category="Kit", rarity="rare",
                description="Intenzivní červený dres s tmavě červenými aerodynamickými boky.",
                unlockPrestige=15, cost=350,
                speedMult=1.016f, strengthMult=1.012f },

            new EquipmentItem { id="kit_cze", displayName="Czech Republic Olympic Kit", category="Kit", rarity="rare",
                description="Oficiální národní dres České republiky s trikolórou a závodním střihem.",
                unlockPrestige=18, cost=380,
                speedMult=1.018f, mentalBonus=0.05f },

            new EquipmentItem { id="kit_usa", displayName="Team USA Track Kit", category="Kit", rarity="rare",
                description="Americký národní dres v tmavě modré a červené s lehkou tkaninou.",
                unlockPrestige=18, cost=380,
                speedMult=1.018f, mentalBonus=0.05f },

            // EPIC DRESY (Elitní dresy s vysokými bonusy)
            new EquipmentItem { id="kit_golden_yellow", displayName="Golden Yellow Lightning Singlet", category="Kit", rarity="epic",
                description="Zářivě žlutý dres s černými geometrickými panely snižujícími odpor vzduchu.",
                unlockPrestige=30, cost=680,
                speedMult=1.028f, enduranceMult=1.018f, mentalBonus=0.06f },

            new EquipmentItem { id="kit_aero_white", displayName="Aero White HyperMesh Singlet", category="Kit", rarity="epic",
                description="Ultra-lehký aerodynamický dres s laserem řezanými ventilačními otvory pro minimální odpor vzduchu.",
                unlockPrestige=35, cost=790,
                speedMult=1.032f, enduranceMult=1.022f, injuryProtect=0.04f },

            new EquipmentItem { id="kit_jam", displayName="Jamaica Sprint Pro Kit", category="Kit", rarity="epic",
                description="Legendární jamajský zeleno-zlatý dres nositelů světových rekordů ve sprintu.",
                unlockPrestige=40, cost=850,
                speedMult=1.036f, reactionBonus=-0.008f, xpMult=1.05f },

            new EquipmentItem { id="kit_gbr", displayName="Great Britain Union Kit", category="Kit", rarity="epic",
                description="Britský závodní dres z kompresního materiálu pro maximální okysličení svalů.",
                unlockPrestige=38, cost=820,
                speedMult=1.030f, enduranceMult=1.025f },

            // LEGENDARY DRESY (Speciální itemy s animovanými vizuálními efekty!)
            new EquipmentItem { id="kit_inferno_flame", displayName="Inferno Flame Phoenix Singlet", category="Kit", rarity="legendary",
                description="Legendární plamenný dres s hořícími částicemi a ohnivou aurou. Spaluje dráhu nevídanou rychlostí!",
                unlockPrestige=60, cost=2500,
                speedMult=1.060f, strengthMult=1.045f, reactionBonus=-0.015f, xpMult=1.10f },

            new EquipmentItem { id="kit_cosmic_void", displayName="Cosmic Void Galaxy Singlet", category="Kit", rarity="legendary",
                description="Legendární dres z temné hmoty pulzující hvězdným prachem a rotující galaktickou aurou.",
                unlockPrestige=65, cost=2800,
                speedMult=1.065f, enduranceMult=1.055f, mentalBonus=0.10f, xpMult=1.12f },

            new EquipmentItem { id="kit_thunder_bolt", displayName="Thunderbolt Lightning Suit", category="Kit", rarity="legendary",
                description="Legendární oblek napájený blesky a elektrickými výboji. Dává bleskovou akceleraci a reakci.",
                unlockPrestige=70, cost=2600,
                speedMult=1.062f, reactionBonus=-0.020f, strengthMult=1.040f, xpMult=1.10f },

            new EquipmentItem { id="kit_golden_emperor", displayName="Golden Emperor Championship Regalia", category="Kit", rarity="legendary",
                description="Posvátné zlaté roucho vyzařující zlaté paprsky a božskou auru světového šampiona.",
                unlockPrestige=80, cost=3000,
                speedMult=1.070f, enduranceMult=1.060f, strengthMult=1.060f, reactionBonus=-0.018f, mentalBonus=0.15f, xpMult=1.20f },

            // ── Compression ───────────────────────────────────────────────────────
            new EquipmentItem { id="comp_01", displayName="Basic Calf Sleeves", category="Compression", rarity="common",
                description="Reduces muscle vibration and DOMS post-race.",
                unlockPrestige=0, cost=25,
                enduranceMult=1.005f, injuryProtect=0.03f },

            new EquipmentItem { id="comp_02", displayName="ProRecovery Full Suit", category="Compression", rarity="rare",
                description="Full-body graduated compression. Speeds recovery between events.",
                unlockPrestige=20, cost=280,
                enduranceMult=1.012f, injuryProtect=0.08f },

            // ── Middle-distance specific ──────────────────────────────────────────
            // Distance racing flats: endurance-focused, lighter sole than sprint spikes
            new EquipmentItem { id="mid_01", displayName="Distance Racing Flat", category="Spikes", rarity="rare",
                description="Low-profile racing flat designed for 800m–1500m. Optimised for aerobic efficiency.",
                unlockPrestige=5, cost=160,
                speedMult=1.006f, enduranceMult=1.012f, injuryProtect=0.04f },

            new EquipmentItem { id="mid_02", displayName="CarbonFly Distance Shoe", category="Spikes", rarity="epic",
                description="Carbon plate distance racer used by 1500m world record holders.",
                unlockPrestige=25, cost=420,
                speedMult=1.010f, enduranceMult=1.022f, injuryProtect=0.06f, xpMult=1.03f },

            // Altitude training supplement: endurance-dominant nutrition for middle-distance
            new EquipmentItem { id="alt_01", displayName="Altitude Adaptation Protocol", category="Nutrition", rarity="epic",
                description="Simulated altitude nutrition stack — boosts haemoglobin and VO2 efficiency.",
                unlockPrestige=30, cost=500,
                enduranceMult=1.025f, injuryProtect=0.04f, xpMult=1.05f },

            // ── Nutrition ─────────────────────────────────────────────────────────
            new EquipmentItem { id="nut_01", displayName="Basic Supplement Stack", category="Nutrition", rarity="common",
                description="Protein, creatine, and caffeine protocol.",
                unlockPrestige=0, cost=60,
                strengthMult=1.008f, enduranceMult=1.005f },

            new EquipmentItem { id="nut_02", displayName="Elite Performance Protocol", category="Nutrition", rarity="epic",
                description="Altitude-adapted nutrition stack used by top-10 athletes.",
                unlockPrestige=40, cost=600,
                strengthMult=1.018f, enduranceMult=1.015f, injuryProtect=0.06f, xpMult=1.04f },

            // ── Wearable ──────────────────────────────────────────────────────────
            new EquipmentItem { id="wear_01", displayName="Smart Training Band", category="Wearable", rarity="rare",
                description="Real-time biomechanics feedback. +8% XP from training sessions.",
                unlockPrestige=12, cost=200,
                xpMult=1.08f, mentalBonus=0.04f },

            new EquipmentItem { id="wear_02", displayName="AthleteIQ Pro Sensor", category="Wearable", rarity="epic",
                description="AI-powered coaching feedback. Technique XP bonus.",
                unlockPrestige=35, cost=800,
                xpMult=1.15f, mentalBonus=0.08f, reactionBonus=-0.003f },

            new EquipmentItem { id="acc_visor_neon", displayName="Cyber Neon Visor", category="Wearable", rarity="epic",
                description="Sleek glowing cyan visor band over eyes providing advanced HUD analytics.",
                unlockPrestige=40, cost=550,
                speedMult=1.02f, reactionBonus=-0.005f },

            new EquipmentItem { id="acc_aviators", displayName="Golden Aviators", category="Wearable", rarity="epic",
                description="Shiny golden sunglasses for supreme focus and swagger.",
                unlockPrestige=42, cost=600,
                mentalBonus=0.05f },

            new EquipmentItem { id="acc_cape_hero", displayName="Champion Cape", category="Wearable", rarity="legendary",
                description="Rigged flowing red cape designed to flutter majestically down the straight.",
                unlockPrestige=65, cost=1100,
                speedMult=1.03f, strengthMult=1.04f },

            new EquipmentItem { id="acc_wings_cyber", displayName="Cybernetic Wings", category="Wearable", rarity="legendary",
                description="High-tech energy wings on the back for maximum speed boost.",
                unlockPrestige=70, cost=1300,
                speedMult=1.05f, reactionBonus=-0.008f },

            // ── Discipline-specialised gear (only helps its own event) ─────────────
            // Discipline strings match DisciplineProfile.Name (the WorldGameState.focusEvent).
            new EquipmentItem { id="spk_lj", displayName="Long Jump Spike Pro", category="Spikes", rarity="rare",
                description="Stiff forefoot plate tuned for the long-jump board — faster approach, safer takeoff.",
                unlockPrestige=10, cost=260, discipline="Long Jump",
                speedMult=1.020f, strengthMult=1.02f, injuryProtect=0.05f },

            new EquipmentItem { id="spk_tj", displayName="Triple Jump Plate", category="Spikes", rarity="rare",
                description="Reinforced plate that survives the hop-step-jump pounding while keeping board speed.",
                unlockPrestige=12, cost=270, discipline="Triple Jump",
                speedMult=1.018f, strengthMult=1.03f, injuryProtect=0.06f },

            new EquipmentItem { id="spk_110h", displayName="Hurdle Rhythm Spike", category="Spikes", rarity="rare",
                description="Low-drop sprint spike with a rhythm-tuned plate for hurdle clearance.",
                unlockPrestige=10, cost=240, discipline="110m Hurdles",
                speedMult=1.018f, reactionBonus=-0.004f, mentalBonus=0.04f },

            new EquipmentItem { id="spk_100h", displayName="Sprint Hurdle Spike (W)", category="Spikes", rarity="rare",
                description="Tighter-spacing rhythm plate for the 100m hurdles.",
                unlockPrestige=10, cost=240, discipline="100m Hurdles",
                speedMult=1.018f, reactionBonus=-0.004f, mentalBonus=0.04f },

            new EquipmentItem { id="spk_200bend", displayName="Bend Specialist 200m Spike", category="Spikes", rarity="epic",
                description="Asymmetric stiffness for holding speed through the 200m bend.",
                unlockPrestige=18, cost=340, discipline="200m",
                speedMult=1.022f, strengthMult=1.01f },

            new EquipmentItem { id="kit_400lac", displayName="400m Lactate Suit", category="Kit", rarity="epic",
                description="Cooling compression that blunts the 400m lactate fade down the home straight.",
                unlockPrestige=20, cost=360, discipline="400m",
                enduranceMult=1.03f, speedMult=1.006f },

            new EquipmentItem { id="flat_1500", displayName="1500m Economy Flat", category="Spikes", rarity="epic",
                description="Ultra-light carbon flat tuned for 1500m aerobic economy and final-lap kick.",
                unlockPrestige=22, cost=400, discipline="1500m",
                enduranceMult=1.028f, speedMult=1.008f, injuryProtect=0.05f },

            // ── Olympic Championship Kits (Authentic Pro Singlets & Shorts) ────────
            new EquipmentItem { id="kit_nike_pro", displayName="Nike Pro Olympic Singlet", category="Kit", rarity="epic",
                description="Perforated white Dri-FIT aerodynamic racing singlet with split black shorts.",
                unlockPrestige=5, cost=250, speedMult=1.015f, enduranceMult=1.01f },

            new EquipmentItem { id="kit_on_orange", displayName="On Running Solar Gradient Kit", category="Kit", rarity="epic",
                description="High-breathability orange/red gradient speed suit with carbon weave.",
                unlockPrestige=10, cost=320, speedMult=1.020f, enduranceMult=1.015f },

            new EquipmentItem { id="kit_nike_black", displayName="Nike Stealth Black Edition", category="Kit", rarity="rare",
                description="Ultra-lightweight blackout singlet with laser-cut ventilation.",
                unlockPrestige=8, cost=280, speedMult=1.018f },

            new EquipmentItem { id="kit_puma_blue", displayName="Puma Royal Track Elite", category="Kit", rarity="rare",
                description="Classic royal blue national team singlet with matching racing split shorts.",
                unlockPrestige=6, cost=240, speedMult=1.012f, enduranceMult=1.01f },

            new EquipmentItem { id="kit_hoka_rainbow", displayName="Hoka Speed Spectrum Kit", category="Kit", rarity="epic",
                description="White competition singlet with diagonal speed rainbow stripes and blue shorts.",
                unlockPrestige=12, cost=350, speedMult=1.022f, mentalBonus=0.04f },

            new EquipmentItem { id="kit_on_mint", displayName="On Cloud Mint Fresh", category="Kit", rarity="epic",
                description="Cooling mint-green Swiss engineered aerodynamic race kit.",
                unlockPrestige=15, cost=380, enduranceMult=1.025f, speedMult=1.014f },

            new EquipmentItem { id="kit_adidas_purple", displayName="Adidas Prime Camo Kit", category="Kit", rarity="championship",
                description="Championship berry/purple geometric camo speedsuit with aero dimples.",
                unlockPrestige=25, cost=550, speedMult=1.030f, enduranceMult=1.020f, xpMult=1.08f },

            new EquipmentItem { id="kit_nb_volt", displayName="New Balance FuelCell Volt", category="Kit", rarity="epic",
                description="Black to volt-yellow speckled gradient kit with dynamic compression.",
                unlockPrestige=18, cost=420, speedMult=1.024f, reactionBonus=-0.005f },

            new EquipmentItem { id="kit_hoka_teal", displayName="Hoka Ocean Deep Kit", category="Kit", rarity="epic",
                description="Ocean teal gradient racing singlet with matching patterned compression socks.",
                unlockPrestige=16, cost=390, enduranceMult=1.022f, speedMult=1.016f },

            new EquipmentItem { id="kit_adidas_volt", displayName="Adidas 3-Stripes Neon", category="Kit", rarity="championship",
                description="High-visibility neon volt yellow kit with iconic 3-stripes spine ventilation.",
                unlockPrestige=28, cost=600, speedMult=1.032f, mentalBonus=0.06f },

            // ── National Olympic Team Kits (Reprezentační dresy zemí) ──────────────
            new EquipmentItem { id="kit_cze", displayName="Czech Republic National Team Kit", category="Kit", rarity="epic",
                description="Oficiální český národní dres v národní trikolóře (červená/bílá/modrá) s lví siluetou a mikro-úpletem.",
                unlockPrestige=10, cost=350, speedMult=1.022f, enduranceMult=1.020f, mentalBonus=0.05f },

            new EquipmentItem { id="kit_usa", displayName="Team USA Track & Field Speedsuit", category="Kit", rarity="championship",
                description="Official Team USA navy/red aerodynamic speed suit with ventilation micro-mesh.",
                unlockPrestige=20, cost=520, speedMult=1.030f, strengthMult=1.02f, xpMult=1.05f },

            new EquipmentItem { id="kit_jam", displayName="Jamaica Sprint Federation Kit", category="Kit", rarity="championship",
                description="Iconic green and gold Jamaican sprint suit designed for blistering world record velocity.",
                unlockPrestige=22, cost=550, speedMult=1.035f, reactionBonus=-0.010f },

            new EquipmentItem { id="kit_gbr", displayName="Team GB Union Speedsuit", category="Kit", rarity="epic",
                description="British Athletics geometric navy/red/white competition uniform.",
                unlockPrestige=15, cost=420, enduranceMult=1.025f, speedMult=1.020f },

            new EquipmentItem { id="kit_ger", displayName="German National Track Kit", category="Kit", rarity="epic",
                description="Precision German engineering speed kit in monochrome with tricolor gold trims.",
                unlockPrestige=14, cost=400, enduranceMult=1.024f, strengthMult=1.015f },

            new EquipmentItem { id="kit_ken", displayName="Kenya Distance & Sprint Kit", category="Kit", rarity="championship",
                description="Authentic red and green Kenyan national kit imbued with relentless endurance.",
                unlockPrestige=25, cost=580, enduranceMult=1.040f, speedMult=1.018f },

            new EquipmentItem { id="kit_jpn", displayName="Japan Rising Sun Olympic Singlet", category="Kit", rarity="epic",
                description="Minimalist crimson and white Japanese aerodynamic singlet with lightweight cooling.",
                unlockPrestige=12, cost=380, reactionBonus=-0.008f, enduranceMult=1.018f },

            new EquipmentItem { id="kit_can", displayName="Canada Maple Speedsuit", category="Kit", rarity="epic",
                description="Canadian maple leaf crimson/white track and field performance suit.",
                unlockPrestige=12, cost=370, speedMult=1.020f, mentalBonus=0.04f },

            new EquipmentItem { id="kit_ita", displayName="Italy Azzurri Squadra Kit", category="Kit", rarity="epic",
                description="Classic Italian Azzurro blue competition kit with fine tricolore details.",
                unlockPrestige=14, cost=390, speedMult=1.022f, mentalBonus=0.04f },

            new EquipmentItem { id="kit_bra", displayName="Brazil Canarinho Kit", category="Kit", rarity="epic",
                description="Canary yellow and green Brazilian national track team kit.",
                unlockPrestige=15, cost=410, speedMult=1.024f, reactionBonus=-0.006f },

            // ── Olympic Super-Spikes & Footwear by Discipline & Colorways ──────────
            new EquipmentItem { id="spikes_sprint_volt", displayName="Carbon Sprint Super-Spikes (Volt/Cyan)", category="Spikes", rarity="championship",
                description="Ultra-rigid full carbon spike plate tuned for 100m/200m explosive cadence in electric volt.",
                unlockPrestige=25, cost=680, discipline="100m", speedMult=1.042f, reactionBonus=-0.015f, strengthMult=1.04f },

            new EquipmentItem { id="spikes_distance_mint", displayName="HyperFoam Distance Flat (Mint/White)", category="Spikes", rarity="epic",
                description="Supercritical energy-return foam with curved carbon plate for 800m/1500m economy in fresh mint.",
                unlockPrestige=18, cost=480, discipline="1500m", enduranceMult=1.035f, speedMult=1.018f, injuryProtect=0.08f },

            new EquipmentItem { id="spikes_jump_silver", displayName="AeroJump Curve Spike (Pure Silver)", category="Spikes", rarity="epic",
                description="Asymmetric sidewall bracing and sharkskin traction heel for High Jump & Long Jump.",
                unlockPrestige=16, cost=460, discipline="Long Jump", strengthMult=1.05f, speedMult=1.020f, injuryProtect=0.06f },

            new EquipmentItem { id="shoes_throw_black", displayName="SpinPro Circle Ring Shoe (Obsidian Black)", category="Spikes", rarity="epic",
                description="Smooth high-density rotational pivot sole for friction-free spin in the shot & discus ring.",
                unlockPrestige=16, cost=450, discipline="Shot Put", strengthMult=1.065f, mentalBonus=0.05f },
            new EquipmentItem { id="spikes_nike_maxfly", displayName="Nike Air Zoom Maxfly Super-Spike", category="Spikes", rarity="championship",
                description="Zoom Air pods and full-length Flyplate carbon plate for explosive sprint launch.",
                unlockPrestige=25, cost=650, speedMult=1.038f, reactionBonus=-0.012f, strengthMult=1.03f },

            new EquipmentItem { id="spikes_on_cloudboom", displayName="On Cloudboom Echo Spikes", category="Spikes", rarity="epic",
                description="Helion HF hyper-foam and carbon Speedboard for high-cadence propulsion.",
                unlockPrestige=15, cost=450, speedMult=1.026f, enduranceMult=1.020f },

            new EquipmentItem { id="spikes_puma_evospeed", displayName="Puma evoSPEED Nitro Elite", category="Spikes", rarity="epic",
                description="NITRO Elite nitrogen-infused foam with ultra-stiff carbon PWRPLATE.",
                unlockPrestige=18, cost=490, speedMult=1.028f, reactionBonus=-0.008f },

            new EquipmentItem { id="spikes_adidas_primesp2", displayName="Adidas Adizero Prime SP2", category="Spikes", rarity="championship",
                description="Lightstrike Pro cushioning and engineered carbon spike plate for world record pace.",
                unlockPrestige=30, cost=720, speedMult=1.040f, reactionBonus=-0.014f, xpMult=1.06f },

            // ── Pro Athlete Accessories & Wearables ───────────────────────────────
            new EquipmentItem { id="wearable_garmin_forerunner", displayName="Pro GPS Biometric Watch", category="Wearable", rarity="rare",
                description="Real-time cadence and stride length tracking with haptic pace pacing.",
                unlockPrestige=5, cost=220, enduranceMult=1.015f, mentalBonus=0.03f },

            new EquipmentItem { id="wearable_aero_sunglasses", displayName="Aero Competition Visor Shades", category="Wearable", rarity="epic",
                description="Frameless toric lens reducing aerodynamic drag and glare on the track.",
                unlockPrestige=12, cost=340, speedMult=1.010f, mentalBonus=0.05f },

            new EquipmentItem { id="wearable_headband_pro", displayName="Athletic Sweatband / Headband", category="Wearable", rarity="common",
                description="Moisture-wicking microfiber headband keeping focus crystal sharp.",
                unlockPrestige=2, cost=90, mentalBonus=0.02f },

            new EquipmentItem { id="wearable_arm_sleeves", displayName="Aero Compression Arm Sleeves", category="Compression", rarity="rare",
                description="Graduated compression sleeves optimizing arm-swing recovery and muscle warmth.",
                unlockPrestige=8, cost=180, enduranceMult=1.018f, injuryProtect=0.04f },

            // ── Field-event specialised gear (throws / jumps) ──────────────────────
            // Discipline strings match FieldEventPerformanceService events.
            new EquipmentItem { id="grip_jav", displayName="Javelin Grip + Bracing Spike", category="Spikes", rarity="epic",
                description="Cord grip and bracing spike that convert run-up speed into release velocity.",
                unlockPrestige=20, cost=360, discipline="Javelin",
                strengthMult=1.05f, speedMult=1.012f },

            new EquipmentItem { id="boot_discus", displayName="Discus Circle Boots", category="Spikes", rarity="epic",
                description="Flat rotational sole for the discus circle — grip without snagging the spin.",
                unlockPrestige=22, cost=380, discipline="Discus",
                strengthMult=1.06f, mentalBonus=0.05f },

            new EquipmentItem { id="boot_shot", displayName="Shot Put Throw Shoe", category="Spikes", rarity="epic",
                description="Stable glide/rotation shoe for the shot circle.",
                unlockPrestige=22, cost=380, discipline="Shot Put",
                strengthMult=1.06f, mentalBonus=0.05f },

            new EquipmentItem { id="spk_hj", displayName="High Jump Curve Spike", category="Spikes", rarity="rare",
                description="Asymmetric plate for the high-jump curve and plant foot.",
                unlockPrestige=12, cost=280, discipline="High Jump",
                strengthMult=1.04f, speedMult=1.02f, injuryProtect=0.05f },

            new EquipmentItem { id="pole_pv", displayName="Pro Vault Pole", category="Wearable", rarity="championship",
                description="Tuned-stiffness competition vault pole — more energy return on plant.",
                unlockPrestige=30, cost=700, discipline="Pole Vault",
                strengthMult=1.05f, speedMult=1.02f, mentalBonus=0.06f },

            // ── Avatars (cosmetic body swap — ties into the skinned-body pipeline) ──
            new EquipmentItem { id="avatar_classic", displayName="Classic Runner", category="Avatar", rarity="common",
                description="The stylised in-house athlete model. Light and clean.",
                unlockPrestige=0, cost=0, assetKey="AthleteBody" },

            new EquipmentItem { id="avatar_photoreal", displayName="Pro Athlete (Photoreal)", category="Avatar", rarity="epic",
                description="A scan-quality photoreal male sprinter in race kit. Looks the part on the start line.",
                unlockPrestige=0, cost=900, assetKey="CustomAthleteBody" },

            new EquipmentItem { id="avatar_photoreal_f", displayName="Pro Athlete (Photoreal, Female)", category="Avatar", rarity="epic",
                description="A scan-quality photoreal female sprinter in race kit.",
                unlockPrestige=0, cost=900, assetKey="AthleteFemale" },

            new EquipmentItem { id="avatar_rookie", displayName="Rookie Runner", category="Avatar", rarity="common",
                description="Základní tréninkový model běžce pro nováčky.",
                unlockPrestige=0, cost=100, assetKey="Avatar_Rookie" },

            new EquipmentItem { id="avatar_veteran", displayName="Veteran Runner", category="Avatar", rarity="common",
                description="Zkušený vytrvalostní běžec. Přidává bonus k výdrži a soustředění.",
                unlockPrestige=5, cost=150, assetKey="Avatar_Veteran",
                enduranceMult=1.01f, mentalBonus=0.02f },

            new EquipmentItem { id="avatar_cyborg", displayName="Cyborg Athlete", category="Avatar", rarity="rare",
                description="Běžecký kyborg s integrovaným kovovým ramenem a mechanickými částmi.",
                unlockPrestige=12, cost=300, assetKey="Avatar_Cyborg",
                strengthMult=1.03f, speedMult=1.01f },

            new EquipmentItem { id="avatar_cyber", displayName="Cyber Runner", category="Avatar", rarity="rare",
                description="Běžec z neonové budoucnosti s kybernetickými doplňky. Vyšší reakce a rychlost.",
                unlockPrestige=15, cost=350, assetKey="Avatar_Cyber",
                reactionBonus=-0.005f, speedMult=1.02f },

            new EquipmentItem { id="avatar_ninja", displayName="Shadow Ninja", category="Avatar", rarity="epic",
                description="Tichý nindža stínů. Extrémní rychlost a bleskové reflexy na startu.",
                unlockPrestige=25, cost=600, assetKey="Avatar_Ninja",
                speedMult=1.03f, reactionBonus=-0.008f },

            new EquipmentItem { id="avatar_super", displayName="Super Athlete", category="Avatar", rarity="epic",
                description="Geneticky vylepšený superatlet se zvětšenou svalovou strukturou a obrovskou silou.",
                unlockPrestige=30, cost=650, assetKey="Avatar_Super",
                strengthMult=1.06f, enduranceMult=1.03f },

            new EquipmentItem { id="avatar_quantum", displayName="Quantum Runner", category="Avatar", rarity="epic",
                description="Kvantový běžec obklopený zářící fialovou energií. Zvyšuje zisk XP.",
                unlockPrestige=35, cost=700, assetKey="Avatar_Quantum",
                speedMult=1.045f, xpMult=1.08f },

            new EquipmentItem { id="avatar_gold", displayName="Golden Champion", category="Avatar", rarity="legendary",
                description="Zlatý šampion zářící čistým kovem. Všestranné a obrovské bonusy ke všem statistikám.",
                unlockPrestige=50, cost=1500, assetKey="Avatar_Gold",
                speedMult=1.06f, strengthMult=1.08f, mentalBonus=0.10f, xpMult=1.15f },

            new EquipmentItem { id="avatar_alien", displayName="Alien Sprinter", category="Avatar", rarity="legendary",
                description="Mimozemský sprinter se zvětšenou hlavou a zelenou kůží. Maximální rychlost a reakce.",
                unlockPrestige=60, cost=1800, assetKey="Avatar_Alien",
                speedMult=1.08f, reactionBonus=-0.012f, enduranceMult=1.05f },

            new EquipmentItem { id="avatar_magma", displayName="Magma Overlord", category="Avatar", rarity="legendary",
                description="Magmový pán složený z tekuté lávy a popela. Odolnost proti zranění a masivní síla.",
                unlockPrestige=70, cost=2000, assetKey="Avatar_Magma",
                strengthMult=1.12f, speedMult=1.05f, injuryProtect=0.20f },

            new EquipmentItem { id="avatar_robot", displayName="Robot Champion", category="Avatar", rarity="legendary",
                description="Kovový robotický šampion z budoucnosti s bleskovými reakcemi a pevnou konstrukcí.",
                unlockPrestige=80, cost=2200, assetKey="Avatar_Robot",
                speedMult=1.06f, strengthMult=1.10f, enduranceMult=1.04f, reactionBonus=-0.010f },

            new EquipmentItem { id="avatar_gladiator", displayName="Gladiator", category="Avatar", rarity="legendary",
                description="Starověký gladiátor v těžké zbroji s ocelovou helmou a nepřemožitelným odhodláním.",
                unlockPrestige=90, cost=2500, assetKey="Avatar_Gladiator",
                speedMult=1.05f, strengthMult=1.12f, enduranceMult=1.05f, mentalBonus=0.08f },

            new EquipmentItem { id="avatar_cosmo", displayName="Cosmonaut", category="Avatar", rarity="legendary",
                description="Astronaut z hlubokého vesmíru v bílém skafandru se zlatou helmou. Extrémní vytrvalost a soustředění.",
                unlockPrestige=85, cost=2300, assetKey="Avatar_Cosmo",
                speedMult=1.06f, enduranceMult=1.06f, mentalBonus=0.10f },

            new EquipmentItem { id="avatar_steam", displayName="Steampunk Automaton", category="Avatar", rarity="legendary",
                description="Měděný mechanický běžec s ozubenými koly a parním pohonem. Zdrcující síla a ochrana kloubů.",
                unlockPrestige=88, cost=2100, assetKey="Avatar_Steam",
                strengthMult=1.12f, injuryProtect=0.08f },

            new EquipmentItem { id="avatar_spectre", displayName="Shadow Spectre", category="Avatar", rarity="legendary",
                description="Fialový přízrak stvořený z čisté energie s bílými zářícími oči. Zvyšuje rychlost a získané zkušenosti.",
                unlockPrestige=95, cost=2600, assetKey="Avatar_Spectre",
                speedMult=1.07f, xpMult=1.15f },

            new EquipmentItem { id="avatar_dragon", displayName="Dragon Warrior", category="Avatar", rarity="legendary",
                description="Legendární dračí běžec s červenými šupinami, rohy a křídly. Obrovská síla a zrychlení.",
                unlockPrestige=99, cost=3000, assetKey="Avatar_Dragon",
                speedMult=1.09f, strengthMult=1.15f, reactionBonus=-0.015f, injuryProtect=0.25f },

            new EquipmentItem { id="avatar_valkyrie", displayName="Valkyrie Sprinter", category="Avatar", rarity="legendary",
                description="Legendární severská válečnice s okřídlenou stříbrnou přilbou a hrudním plátem.",
                unlockPrestige=92, cost=2800, assetKey="Avatar_Valkyrie",
                speedMult=1.08f, enduranceMult=1.08f, mentalBonus=0.12f, xpMult=1.20f },

            // Mythic procedural skin — no model asset: DarkAngelSkinBuilder authors the
            // armour, the wings and the halo at runtime over whatever body is loaded.
            new EquipmentItem { id="avatar_dark_angel", displayName="Dark Angel", category="Avatar", rarity="mythic",
                description="Padlá bytost za hranicí světla. Ani člověk, ani božstvo. Jen rychlost, jen temnota, jen vítězství. Spektrální křídla, void aura, stínové stopy, temné halo a vlastní vítězná animace.",
                unlockPrestige=100, cost=5000, assetKey="",
                speedMult=1.10f, enduranceMult=1.09f, strengthMult=1.10f, reactionBonus=-0.018f,
                injuryProtect=0.22f, mentalBonus=0.18f, xpMult=1.25f },

            new EquipmentItem { id="hurdles_dragon", displayName="Dragon Hurdles", category="Hurdles", rarity="epic",
                description="Dračí překážky s červenými šupinami a svítící ohnivou hrazdou.",
                unlockPrestige=45, cost=750, assetKey="Hurdle_Dragon" },

            new EquipmentItem { id="blocks_dragon", displayName="Dragon Blocks", category="Blocks", rarity="epic",
                description="Startovní bloky vytvarované jako červené dračí spáry.",
                unlockPrestige=48, cost=700, assetKey="Blocks_Dragon" },

            new EquipmentItem { id="baton_dragon", displayName="Dragon Baton", category="Implements", rarity="epic",
                description="Štafetový kolík ovinutý dračími šupinami s ohnivě zářícími špičkami.",
                unlockPrestige=40, cost=400, assetKey="Baton_Dragon" },

            new EquipmentItem { id="hurdles_valkyrie", displayName="Valkyrie Hurdles", category="Hurdles", rarity="epic",
                description="Stříbrné překážky zdobené zlatými křídly valkýr.",
                unlockPrestige=46, cost=800, assetKey="Hurdle_Valkyrie" },

            new EquipmentItem { id="blocks_valkyrie", displayName="Valkyrie Blocks", category="Blocks", rarity="epic",
                description="Stříbrné startovní bloky s pozlacenými křídly.",
                unlockPrestige=49, cost=750, assetKey="Blocks_Valkyrie" },

            new EquipmentItem { id="baton_valkyrie", displayName="Valkyrie Baton", category="Implements", rarity="epic",
                description="Stříbrný štafetový kolík s rytinami a křídly valkýr.",
                unlockPrestige=42, cost=450, assetKey="Baton_Valkyrie" },

            new EquipmentItem { id="avatar_solar", displayName="Solar Sentinel", category="Avatar", rarity="legendary",
                description="Legendární sluneční strážce zahalený v planoucí solární energii. Maximální síla a ochrana.",
                unlockPrestige=95, cost=2900, assetKey="Avatar_Solar",
                speedMult=1.09f, strengthMult=1.14f, reactionBonus=-0.012f, injuryProtect=0.20f },

            new EquipmentItem { id="avatar_frost", displayName="Frost Phoenix", category="Avatar", rarity="legendary",
                description="Legendární ledový fénix s krystalickými křídly a rohy z věčného ledu. Vysoká vytrvalost.",
                unlockPrestige=94, cost=2700, assetKey="Avatar_Frost",
                speedMult=1.08f, enduranceMult=1.12f, mentalBonus=0.10f, xpMult=1.15f },

            new EquipmentItem { id="spikes_solar", displayName="Solar Flare Spikes", category="Spikes", rarity="legendary",
                description="Legendární tretry s plamennými solárními ostny. Poskytují maximální rychlost a reakci.",
                unlockPrestige=90, cost=2300,
                speedMult=1.075f, reactionBonus=-0.014f, strengthMult=1.04f },

            new EquipmentItem { id="spikes_frost", displayName="Glacial Frost Spikes", category="Spikes", rarity="legendary",
                description="Legendární ledové tretry s krystalickými hroty. Výrazně zvyšují výdrž a ochranu.",
                unlockPrestige=88, cost=2100,
                speedMult=1.06f, enduranceMult=1.06f, injuryProtect=0.08f },

            new EquipmentItem { id="blocks_solar", displayName="Solar Blocks", category="Blocks", rarity="epic",
                description="Startovní bloky ovinuté planoucí sluneční energií.",
                unlockPrestige=45, cost=720, assetKey="Blocks_Solar" },

            new EquipmentItem { id="hurdles_solar", displayName="Solar Hurdles", category="Hurdles", rarity="epic",
                description="Překážky tvořené planoucí solární energií se zářící světelnou hrazdou.",
                unlockPrestige=47, cost=780, assetKey="Hurdle_Solar" },

            new EquipmentItem { id="baton_solar", displayName="Solar Baton", category="Implements", rarity="epic",
                description="Štafetový kolík ovinutý planoucí sluneční energií se zářícími konci.",
                unlockPrestige=41, cost=420, assetKey="Baton_Solar" },

            new EquipmentItem { id="avatar_void", displayName="Cosmic Void", category="Avatar", rarity="legendary",
                description="Běžec z hlubokého vesmíru zahalený do temné hmoty s pulzující fialovou energií.",
                unlockPrestige=96, cost=3100, assetKey="Avatar_Void",
                speedMult=1.10f, strengthMult=1.12f, reactionBonus=-0.015f, mentalBonus=0.08f },

            new EquipmentItem { id="avatar_emerald", displayName="Emerald Wilds", category="Avatar", rarity="legendary",
                description="Přírodní strážce s parožím a křídly z listů hvozdu. Zvyšuje sílu a vytrvalost.",
                unlockPrestige=95, cost=2950, assetKey="Avatar_Emerald",
                speedMult=1.07f, strengthMult=1.15f, enduranceMult=1.10f, injuryProtect=0.15f },

            new EquipmentItem { id="spikes_void", displayName="Void Spikes", category="Spikes", rarity="legendary",
                description="Legendární tretry s ostny z temné hmoty a fialovým zářícím profilem.",
                unlockPrestige=91, cost=2400,
                speedMult=1.08f, reactionBonus=-0.015f },

            new EquipmentItem { id="spikes_emerald", displayName="Emerald Spikes", category="Spikes", rarity="legendary",
                description="Legendární tretry propletené šlahouny hvozdu s ostrými smaragdovými hroty.",
                unlockPrestige=89, cost=2200,
                speedMult=1.065f, enduranceMult=1.07f, injuryProtect=0.05f },

            new EquipmentItem { id="blocks_void", displayName="Void Blocks", category="Blocks", rarity="epic",
                description="Startovní bloky z černé obsidianové hmoty s pulzující fialovou energií.",
                unlockPrestige=46, cost=750, assetKey="Blocks_Void" },

            new EquipmentItem { id="blocks_emerald", displayName="Emerald Blocks", category="Blocks", rarity="epic",
                description="Startovní bloky s dřevěným dekorem a zeleně svítícími přítlačnými deskami.",
                unlockPrestige=44, cost=710, assetKey="Blocks_Emerald" },

            new EquipmentItem { id="hurdles_void", displayName="Void Hurdles", category="Hurdles", rarity="epic",
                description="Kosmické překážky s temným profilem a fialově zářící hrazdou.",
                unlockPrestige=48, cost=810, assetKey="Hurdle_Void" },

            new EquipmentItem { id="hurdles_emerald", displayName="Emerald Hurdles", category="Hurdles", rarity="epic",
                description="Dřevěné překážky ovinuté břečťanem se smaragdově svítící hrazdou.",
                unlockPrestige=46, cost=760, assetKey="Hurdle_Emerald" },

            new EquipmentItem { id="baton_void", displayName="Void Baton", category="Implements", rarity="epic",
                description="Štafetový kolík z temné hmoty se zářícím fialovým jádrem.",
                unlockPrestige=42, cost=440, assetKey="Baton_Void" },

            new EquipmentItem { id="baton_emerald", displayName="Emerald Baton", category="Implements", rarity="epic",
                description="Štafetový kolík z divokého dřeva s vyrytými runami lesa a smaragdovými konci.",
                unlockPrestige=40, cost=410, assetKey="Baton_Emerald" },

            // ── Expanded National Olympic Team Speedsuits ─────────────────────────
            new EquipmentItem { id="kit_fra", displayName="France Équipe Tricolore Speedsuit", category="Kit", rarity="epic",
                description="Bleu de France aerodynamic speedsuit with white/red side panels and rooster emblem.",
                unlockPrestige=16, cost=430, speedMult=1.025f, enduranceMult=1.020f },

            new EquipmentItem { id="kit_esp", displayName="Spain Roja Furia Track Singlet", category="Kit", rarity="epic",
                description="Fiery red and yellow Spanish federation racing singlet with laser-cut breathability.",
                unlockPrestige=15, cost=410, speedMult=1.024f, mentalBonus=0.05f },

            new EquipmentItem { id="kit_ned", displayName="Netherlands Oranje Speedsuit", category="Kit", rarity="championship",
                description="Vibrant royal orange Dutch speedsuit designed for maximum top-end bend velocity.",
                unlockPrestige=24, cost=560, speedMult=1.034f, reactionBonus=-0.008f },

            new EquipmentItem { id="kit_aus", displayName="Australia Green & Gold Track Elite", category="Kit", rarity="epic",
                description="Australian Athletics green and gold competition singlet with sun protection micro-mesh.",
                unlockPrestige=16, cost=420, enduranceMult=1.026f, speedMult=1.020f },

            new EquipmentItem { id="kit_nor", displayName="Norway Viking Aero Speedsuit", category="Kit", rarity="championship",
                description="Scandinavian midnight navy and crimson racing suit engineered in wind tunnels.",
                unlockPrestige=26, cost=620, enduranceMult=1.038f, speedMult=1.032f, mentalBonus=0.06f },

            new EquipmentItem { id="kit_swe", displayName="Sweden Tre Kronor Singlet", category="Kit", rarity="epic",
                description="Classic blue and yellow Swedish national kit with ultra-light carbon weave.",
                unlockPrestige=14, cost=390, speedMult=1.022f, enduranceMult=1.020f },

            new EquipmentItem { id="kit_pol", displayName="Poland White Eagle Speedsuit", category="Kit", rarity="epic",
                description="Pure white and crimson Polish federation suit with high-compression quadriceps support.",
                unlockPrestige=14, cost=400, strengthMult=1.02f, speedMult=1.020f },

            new EquipmentItem { id="kit_eth", displayName="Ethiopia Green Gold Distance Kit", category="Kit", rarity="championship",
                description="Historic Ethiopian national green, yellow, and red uniform imbued with relentless pacing.",
                unlockPrestige=25, cost=590, enduranceMult=1.045f, speedMult=1.015f },

            new EquipmentItem { id="kit_rsa", displayName="South Africa Protea Sprint Suit", category="Kit", rarity="epic",
                description="Rainbow nation green and gold geometric sprint suit with dynamic explosive panels.",
                unlockPrestige=18, cost=460, speedMult=1.028f, reactionBonus=-0.007f },

            new EquipmentItem { id="kit_sui", displayName="Switzerland Precision Alpine Singlet", category="Kit", rarity="epic",
                description="Crimson red with Swiss cross precision engineering and cooling micro-channels.",
                unlockPrestige=15, cost=420, enduranceMult=1.024f, mentalBonus=0.05f },

            // ── Comprehensive Throwing Implements Arsenal ─────────────────────────
            new EquipmentItem { id="discus_carbon_pro", displayName="Nishi Super Carbon Gold Discus", category="Implements", rarity="epic",
                description="90% rim weight carbon discus for unmatched gyroscopic high-speed rotation.",
                unlockPrestige=35, cost=680, discipline="Discus",
                strengthMult=1.075f, speedMult=1.025f },

            new EquipmentItem { id="discus_plasma_cyclone", displayName="Plasma Cyclone Energy Discus", category="Implements", rarity="legendary",
                description="Rotating plasma core creates miniature aerodynamic vortex for soaring air time.",
                unlockPrestige=88, cost=2300, discipline="Discus",
                strengthMult=1.15f, speedMult=1.06f, mentalBonus=0.08f },

            new EquipmentItem { id="javelin_titanium_pierce", displayName="Titanium Precision Needle Javelin", category="Implements", rarity="epic",
                description="Narrow profile titanium tip designed for zero drag in crosswinds (90m+ rating).",
                unlockPrestige=40, cost=780, discipline="Javelin",
                strengthMult=1.085f, speedMult=1.035f },

            new EquipmentItem { id="javelin_valkyrie_storm", displayName="Valkyrie Storm Runic Spear", category="Implements", rarity="legendary",
                description="Engraved with ancient lightning runes that crackle with electrical discharge upon release.",
                unlockPrestige=90, cost=2600, discipline="Javelin",
                strengthMult=1.16f, speedMult=1.07f, mentalBonus=0.10f },

            new EquipmentItem { id="pole_nano_titanium", displayName="Nano-Titanium Elastic Vaulting Pole", category="Implements", rarity="epic",
                description="Ultra-high flex composite delivering maximum recoil snap at the top of the vault.",
                unlockPrestige=45, cost=850, discipline="Pole Vault",
                strengthMult=1.08f, speedMult=1.04f },

            new EquipmentItem { id="pole_gravity_warp", displayName="Zero-Gravity Space Vaulting Pole", category="Implements", rarity="legendary",
                description="Space-age superconductor core completely eliminates gravitational drag during bar clearance.",
                unlockPrestige=92, cost=2700, discipline="Pole Vault",
                strengthMult=1.15f, speedMult=1.08f, mentalBonus=0.12f },

            new EquipmentItem { id="shot_tungsten_ultra", displayName="Tungsten Superdense 115mm Shot", category="Implements", rarity="epic",
                description="Minimal legal diameter puts maximum explosive force into the center of the palm.",
                unlockPrestige=38, cost=740, discipline="Shot Put",
                strengthMult=1.09f, mentalBonus=0.04f },

            new EquipmentItem { id="shot_neutron_core", displayName="Neutron Star Collapsed Core Shot", category="Implements", rarity="legendary",
                description="Forged from ultra-dense collapsed stellar matter with a deep pulsing gravitational field.",
                unlockPrestige=95, cost=2800, discipline="Shot Put",
                strengthMult=1.18f, mentalBonus=0.10f },

            new EquipmentItem { id="blocks_force_telemetry", displayName="Smart Telemetry Force-Plate Blocks", category="Blocks", rarity="epic",
                description="Integrated piezoelectric force transducers optimize push-off vector and reaction timing.",
                unlockPrestige=42, cost=820,
                reactionBonus=-0.012f, speedMult=1.025f, strengthMult=1.03f },

            new EquipmentItem { id="blocks_anti_grav", displayName="Magnetic Kinetic Propulsion Blocks", category="Blocks", rarity="legendary",
                description="Linear magnetic acceleration gives instantaneous catapult drive out of the set position.",
                unlockPrestige=88, cost=2200,
                reactionBonus=-0.020f, speedMult=1.055f, strengthMult=1.06f },
        };

        // ── Compound stats ────────────────────────────────────────────────────────
        public struct CompoundStats
        {
            public float speedMult;
            public float enduranceMult;
            public float reactionBonus;
            public float strengthMult;
            public float injuryProtect;
            public float mentalBonus;
            public float xpMult;
        }

        /// <summary>
        /// Aggregates equipped items into a single CompoundStats struct.
        /// <paramref name="discipline"/>: when null, only all-round gear counts
        /// (discipline-specialised items are ignored — used for training/XP); when a
        /// specific event id, all-round gear PLUS gear targeting that event count.
        /// </summary>
        public static CompoundStats Calculate(IEnumerable<string> equippedIds, string discipline = null)
        {
            var result = new CompoundStats
            {
                speedMult     = 1f,
                enduranceMult = 1f,
                strengthMult  = 1f,
                xpMult        = 1f,
            };

            var lookup = new HashSet<string>(equippedIds);
            foreach (var item in Catalog)
            {
                if (!lookup.Contains(item.id)) continue;
                // Discipline gate: all-round items always apply; specialised items
                // only when competing in their event.
                if (!string.IsNullOrEmpty(item.discipline) &&
                    !string.Equals(item.discipline, discipline, StringComparison.OrdinalIgnoreCase))
                {
                    continue;
                }
                result.speedMult      *= item.speedMult;
                result.enduranceMult  *= item.enduranceMult;
                result.reactionBonus  += item.reactionBonus;
                result.strengthMult   *= item.strengthMult;
                result.injuryProtect  += item.injuryProtect;
                result.mentalBonus    += item.mentalBonus;
                result.xpMult         *= item.xpMult;
            }

            // Setový bonus: kompletní dres jednoho tématu přidá navrch.
            foreach (var set in AthleteWardrobeCatalog.Sets)
            {
                int worn = 0;
                foreach (var item in Catalog)
                {
                    if (item.setId == set.id && lookup.Contains(item.id)) worn++;
                }
                if (worn < set.requiredPieces) continue;
                result.speedMult     *= set.speedMult;
                result.enduranceMult *= set.enduranceMult;
                result.strengthMult  *= set.strengthMult;
                result.xpMult        *= set.xpMult;
                result.reactionBonus += set.reactionBonus;
                result.injuryProtect += set.injuryProtect;
                result.mentalBonus   += set.mentalBonus;
            }

            // Cap bonuses to avoid runaway compounding
            result.speedMult      = Mathf.Min(result.speedMult,     1.12f);
            result.enduranceMult  = Mathf.Min(result.enduranceMult, 1.10f);
            result.reactionBonus  = Mathf.Max(result.reactionBonus, -0.025f);
            result.injuryProtect  = Mathf.Min(result.injuryProtect, 0.30f);
            result.xpMult         = Mathf.Min(result.xpMult,        1.30f);

            return result;
        }

        /// <summary>Items available to a player at given prestige level.</summary>
        public static List<EquipmentItem> GetAvailable(int prestige)
        {
            var result = new List<EquipmentItem>();
            foreach (var item in Catalog)
                if (item.unlockPrestige <= prestige) result.Add(item);
            return result;
        }

        public static EquipmentItem FindById(string id)
        {
            if (string.IsNullOrEmpty(id)) return null;
            foreach (var item in Catalog)
                if (string.Equals(item.id, id, StringComparison.OrdinalIgnoreCase)) return item;
            return null;
        }

        /// <summary>
        /// Reads equipped item IDs from WorldGameState.inventory (keys prefixed with
        /// "item_equipped_") and returns the aggregated CompoundStats for the player.
        ///
        /// This is the canonical call site for any system that needs equipment bonuses
        /// (race simulation, training XP, injury risk) without knowing the storage format.
        /// </summary>
        public static CompoundStats GetEquipmentStats(WorldGameState state)
        {
            return Calculate(EquippedIds(state));
        }

        /// <summary>
        /// As <see cref="GetEquipmentStats(WorldGameState)"/> but also applies gear
        /// specialised for <paramref name="discipline"/> — call this from the race
        /// simulation with the event being contested.
        /// </summary>
        public static CompoundStats GetEquipmentStats(WorldGameState state, string discipline)
        {
            return Calculate(EquippedIds(state), discipline);
        }

        /// <summary>Resources/Models body to render for the equipped Avatar item
        /// (defaults to the photoreal athlete when none is equipped).</summary>
        public static string GetEquippedAvatarAsset(WorldGameState state)
        {
            foreach (var id in EquippedIds(state))
            {
                var item = FindById(id);
                if (item != null && item.category == "Avatar" && !string.IsNullOrEmpty(item.assetKey))
                    return item.assetKey;
            }
            return "CustomAthleteBody";
        }

        /// <summary>
        /// Skutečně oblečená položka kategorie Avatar, nebo null.
        ///
        /// Na rozdíl od <see cref="GetEquippedAvatarAsset"/> nevrací výchozí
        /// tělo — díky tomu se pozná „hráč nemá žádný avatar" a může nastoupit
        /// nové tělo se šatníkem.
        /// </summary>
        public static EquipmentItem GetEquippedAvatarItem(WorldGameState state)
        {
            foreach (var id in EquippedIds(state))
            {
                var item = FindById(id);
                if (item != null && item.category == "Avatar" && !string.IsNullOrEmpty(item.assetKey))
                {
                    return item;
                }
            }
            return null;
        }

        public static bool HasEpicOrLegendaryAvatar(WorldGameState state)
        {
            if (state == null) return false;
            foreach (var id in EquippedIds(state))
            {
                var item = FindById(id);
                if (item != null && item.category == "Avatar" && 
                    (string.Equals(item.rarity, "epic", StringComparison.OrdinalIgnoreCase) || 
                     string.Equals(item.rarity, "legendary", StringComparison.OrdinalIgnoreCase) ||
                     string.Equals(item.rarity, "mythic", StringComparison.OrdinalIgnoreCase)))
                    return true;
            }
            return false;
        }

        private static List<string> EquippedIds(WorldGameState state)
        {
            var equippedIds = new List<string>();
            if (state?.inventory != null)
            {
                const string prefix = "item_equipped_";
                foreach (var entry in state.inventory)
                    if (entry.quantity > 0 && entry.itemId != null &&
                        entry.itemId.StartsWith(prefix, StringComparison.OrdinalIgnoreCase))
                        equippedIds.Add(entry.itemId.Substring(prefix.Length));
            }
            return equippedIds;
        }
    }
}
