using System;
using System.Collections.Generic;
using UnityEngine;

/// Manages campus world visual state, zone prop configuration, and progression-based upgrades.
/// Covers items 101-200 of the RunCyra upgrade plan.
public static class CampusWorldService
{
    // ── ZONE IDENTIFIER CONSTANTS ─────────────────────────────────────────────

    public const string ZoneStadium   = "stadium";
    public const string ZoneLab       = "lab";
    public const string ZoneShop      = "shop";
    public const string ZoneMuseum    = "museum";
    public const string ZoneGym       = "gym";
    public const string ZoneRecovery  = "recovery";
    public const string ZoneCoach     = "coach";
    public const string ZoneNutrition = "nutrition";
    public const string ZoneTravel    = "travel";
    public const string ZoneMedia     = "media";

    private static readonly string[] AllZoneIds =
    {
        ZoneStadium, ZoneLab, ZoneShop, ZoneMuseum, ZoneGym,
        ZoneRecovery, ZoneCoach, ZoneNutrition, ZoneTravel, ZoneMedia,
    };

    // ── DATA CLASSES ──────────────────────────────────────────────────────────

    /// Full per-zone visual and prop configuration derived from WorldGameState.
    public class CampusZoneConfig
    {
        public string zoneId              = string.Empty;
        public string displayName         = string.Empty;
        public int    level               = 1;
        public bool   isUnlocked          = true;
        public string landmarkLabel       = string.Empty;
        public Color  heroColor           = RunCyraDesignSystem.BroadcastPrimary;
        public string heroBannerLabel     = string.Empty;
        public float  npcDensity          = 0.10f;
        public float  lightingIntensity   = 1.0f;
        public bool   showSignage         = true;
        public int    sponsorBannerCount  = 0;
        public bool   hasPrestigeRibbon   = false;
        public bool   hasChampionBanner   = false;
        public string buildingFrontageName = string.Empty;
    }

    /// Aggregated world configuration controlling global campus visuals.
    public class CampusWorldConfig
    {
        public List<CampusZoneConfig> allZones            = new List<CampusZoneConfig>();
        public float  crowdDensity                        = 0.15f;
        public bool   hasFountainActive                   = false;
        public bool   hasFlagMotion                       = true;
        public bool   hasWeatherEffects                   = false;
        public bool   hasDistantCityGlow                  = false;
        public int    fogLayerCount                       = 1;
        public bool   hasNightPathwayLights               = false;
        public string atmosphereId                        = "dusk";
        public int    prestige                            = 0;
        public int    currentSeason                       = 1;
    }

    // ── PUBLIC API ────────────────────────────────────────────────────────────

    /// Derives a complete <see cref="CampusWorldConfig"/> from the current
    /// <paramref name="state"/>, including per-zone configs for all 10 campus zones.
    public static CampusWorldConfig BuildCampusConfig(WorldGameState state)
    {
        if (state == null) throw new ArgumentNullException(nameof(state));

        var config = new CampusWorldConfig
        {
            prestige      = state.prestige,
            currentSeason = state.season,
            atmosphereId  = state.initialAtmosphere,

            // Crowd density scales with prestige milestones
            crowdDensity = state.prestige switch
            {
                >= 50 => 1.00f,
                >= 30 => 0.75f,
                >= 15 => 0.55f,
                >= 5  => 0.35f,
                _     => 0.15f,
            },

            hasFountainActive   = state.labLevel >= 2,
            hasFlagMotion       = true,
            hasWeatherEffects   = state.stadiumTier >= 2,
            hasDistantCityGlow  = state.stadiumTier >= 3,

            fogLayerCount = state.stadiumTier switch
            {
                >= 4 => 3,
                >= 3 => 2,
                _    => 1,
            },
        };

        // Night pathway lights: any zone at level 2 or above
        bool anyZoneLevel2 = false;
        foreach (var zoneId in AllZoneIds)
        {
            if (GetZoneLevelFromState(zoneId, state) >= 2)
            {
                anyZoneLevel2 = true;
                break;
            }
        }
        config.hasNightPathwayLights = anyZoneLevel2;

        // Build per-zone configs
        foreach (var zoneId in AllZoneIds)
        {
            int level = GetZoneLevelFromState(zoneId, state);
            config.allZones.Add(BuildZoneConfig(zoneId, level, state));
        }

        return config;
    }

    /// Builds a <see cref="CampusZoneConfig"/> for a single zone.
    public static CampusZoneConfig BuildZoneConfig(string zoneId, int level, WorldGameState state)
    {
        if (state == null) throw new ArgumentNullException(nameof(state));

        var cfg = new CampusZoneConfig
        {
            zoneId       = zoneId,
            level        = level,
            isUnlocked   = level >= 1,
            npcDensity   = Mathf.Clamp01(level * 0.20f + 0.10f),
            showSignage  = level >= 1,
            sponsorBannerCount = Mathf.Max(0, level - 1),
            hasPrestigeRibbon  = state.prestige >= 10 && level >= 2,
            hasChampionBanner  = state.goldMedals >= 1 && level >= 2,
            lightingIntensity  = 0.80f + level * 0.10f,
        };

        switch (zoneId)
        {
            case ZoneStadium:
                cfg.displayName          = "Stadium";
                cfg.landmarkLabel        = "ATHLETICS STADIUM";
                cfg.heroColor            = RunCyraDesignSystem.MeetTierColor(TierIdFromStadiumLevel(state.stadiumTier));
                cfg.heroBannerLabel      = $"STADIUM — TIER {state.stadiumTier}";
                cfg.buildingFrontageName = "Main Athletics Stadium";
                break;

            case ZoneLab:
                cfg.displayName          = "Lab";
                cfg.landmarkLabel        = "PERFORMANCE LAB";
                cfg.heroColor            = RunCyraDesignSystem.BroadcastPrimary;
                cfg.heroBannerLabel      = "PERFORMANCE SCIENCE";
                cfg.buildingFrontageName = "Performance Science Centre";
                break;

            case ZoneShop:
                cfg.displayName          = "Shop";
                cfg.landmarkLabel        = "ATHLETICS STORE";
                cfg.heroColor            = RunCyraDesignSystem.PrestigeGold;
                cfg.heroBannerLabel      = "RUNCYRA STORE";
                cfg.buildingFrontageName = "RunCyra Flagship Store";
                break;

            case ZoneMuseum:
                cfg.displayName          = "Museum";
                cfg.landmarkLabel        = "HALL OF CHAMPIONS";
                cfg.heroColor            = RunCyraDesignSystem.PrestigeGold;
                cfg.heroBannerLabel      = "HALL OF CHAMPIONS";
                cfg.buildingFrontageName = "Athletics Legacy Museum";
                break;

            case ZoneGym:
                cfg.displayName          = "Gym";
                cfg.landmarkLabel        = "STRENGTH HALL";
                cfg.heroColor            = RunCyraDesignSystem.UrgencyHigh;
                cfg.heroBannerLabel      = "STRENGTH & POWER";
                cfg.buildingFrontageName = "Elite Power Gym";
                break;

            case ZoneRecovery:
                cfg.displayName          = "Recovery";
                cfg.landmarkLabel        = "RECOVERY CENTRE";
                cfg.heroColor            = new Color(0.4f, 0.8f, 0.7f, 1f);
                cfg.heroBannerLabel      = "ATHLETE RECOVERY";
                cfg.buildingFrontageName = "Recovery & Wellness Centre";
                break;

            case ZoneCoach:
                cfg.displayName          = "Coach";
                cfg.landmarkLabel        = "COACHING HQ";
                cfg.heroColor            = RunCyraDesignSystem.PrestigeGold * 0.8f;
                cfg.heroBannerLabel      = "COACHING HEADQUARTERS";
                cfg.buildingFrontageName = "Coaching & Tactics HQ";
                break;

            case ZoneNutrition:
                cfg.displayName          = "Nutrition";
                cfg.landmarkLabel        = "NUTRITION LAB";
                cfg.heroColor            = new Color(0.4f, 0.8f, 0.3f, 1f);
                cfg.heroBannerLabel      = "NUTRITION SCIENCE";
                cfg.buildingFrontageName = "Sports Nutrition Laboratory";
                break;

            case ZoneTravel:
                cfg.displayName          = "Travel";
                cfg.landmarkLabel        = "TRAVEL DESK";
                cfg.heroColor            = RunCyraDesignSystem.BroadcastSecondary;
                cfg.heroBannerLabel      = "TRAVEL & LOGISTICS";
                cfg.buildingFrontageName = "Global Travel Office";
                break;

            case ZoneMedia:
                cfg.displayName          = "Media";
                cfg.landmarkLabel        = "MEDIA CENTRE";
                cfg.heroColor            = new Color(0.9f, 0.3f, 0.8f, 1f);
                cfg.heroBannerLabel      = "MEDIA & BROADCAST";
                cfg.buildingFrontageName = "RunCyra Media Centre";
                break;

            default:
                cfg.displayName  = zoneId;
                cfg.landmarkLabel = zoneId.ToUpper();
                cfg.heroColor     = RunCyraDesignSystem.PanelMid;
                break;
        }

        return cfg;
    }

    /// Applies a <see cref="CampusWorldConfig"/> to the live scene hierarchy
    /// under <paramref name="campusRoot"/>.
    public static void ApplyConfigToScene(CampusWorldConfig config, Transform campusRoot)
    {
        if (config == null || campusRoot == null) return;

        foreach (var zoneCfg in config.allZones)
        {
            string zoneRootName = $"Zone_{CapitaliseFirst(zoneCfg.zoneId)}";
            var zoneRoot = campusRoot.Find(zoneRootName);
            if (zoneRoot == null) continue;

            // Signage
            SetChildActive(zoneRoot, "Signage", zoneCfg.showSignage);

            // Prestige ribbon
            SetChildActive(zoneRoot, "PrestigeRibbon", zoneCfg.hasPrestigeRibbon);

            // Champion banner
            SetChildActive(zoneRoot, "ChampionBanner", zoneCfg.hasChampionBanner);

            // Sponsor flags: SponsorFlag_1 … SponsorFlag_4
            for (int f = 1; f <= 4; f++)
            {
                SetChildActive(zoneRoot, $"SponsorFlag_{f}", f <= zoneCfg.sponsorBannerCount);
            }

            // Building accent colour (per-instance material)
            var accentTr = zoneRoot.Find("BuildingAccent");
            if (accentTr != null)
            {
                var renderer = accentTr.GetComponent<Renderer>();
                if (renderer != null)
                {
                    renderer.material = new Material(renderer.sharedMaterial);
                    renderer.material.color = zoneCfg.heroColor;
                }
            }

            // NPC groups: NPCGroup_1 … NPCGroup_N
            int maxGroups        = 5;
            int activeGroupCount = GetNPCGroupActiveCount(zoneCfg.npcDensity, maxGroups);
            for (int g = 1; g <= maxGroups; g++)
            {
                SetChildActive(zoneRoot, $"NPCGroup_{g}", g <= activeGroupCount);
            }
        }
    }

    // ── UTILITY ───────────────────────────────────────────────────────────────

    /// Returns how many NPC groups should be active given a density in [0,1].
    public static int GetNPCGroupActiveCount(float density, int maxGroups)
    {
        return Mathf.FloorToInt(Mathf.Clamp01(density) * maxGroups);
    }

    /// Returns true when night pathway lights should be enabled for this config.
    public static bool ShouldShowNightLights(CampusWorldConfig config)
    {
        return config != null && config.hasNightPathwayLights;
    }

    /// Returns a concise career progression summary string.
    public static string GetProgressionSummary(WorldGameState state)
    {
        if (state == null) return "No state.";
        return $"Season {state.season} — W{state.seasonWeek} | {CareerNarrativeService.GetPhaseDisplayName(state.careerPhase)} | {state.fans} fans | Rank #{state.nationalRank}";
    }

    /// Returns a contextual hint for what the next upgrade level unlocks for a zone.
    public static string GetZoneUpgradeHint(string zoneId, int currentLevel)
    {
        // Each zone has hints for levels 1-4 (index 0 = hint for upgrading from level 1 to 2, etc.)
        return zoneId switch
        {
            ZoneStadium => currentLevel switch
            {
                1 => "Upgrade to Tier 2 to unlock national-level meet invitations and weather effects.",
                2 => "Upgrade to Tier 3 to attract continental competitions and distant city skyline lighting.",
                3 => "Upgrade to Tier 4 to host world-class meets and unlock maximum crowd atmosphere.",
                _ => "Stadium is at maximum tier. World-class facility unlocked.",
            },
            ZoneLab => currentLevel switch
            {
                1 => "Upgrade to Level 2 to activate the campus fountain and unlock biomechanics analysis.",
                2 => "Upgrade to Level 3 to access advanced sprint-phase profiling and recovery optimisation.",
                3 => "Upgrade to Level 4 to unlock altitude simulation and elite performance indexing.",
                _ => "Performance Lab is fully upgraded. Peak science capacity reached.",
            },
            ZoneShop => currentLevel switch
            {
                1 => "Upgrade to Level 2 to stock rare kit items and sponsor gear.",
                2 => "Upgrade to Level 3 to unlock championship-rarity equipment and kit customisation.",
                3 => "Upgrade to Level 4 to access exclusive world-class spike prototypes.",
                _ => "Shop is fully upgraded. All kit tiers available.",
            },
            ZoneMuseum => currentLevel switch
            {
                1 => "Upgrade to Level 2 to display career trophies and unlock medal showcase.",
                2 => "Upgrade to Level 3 to add an interactive records hall and attract visiting fans.",
                3 => "Upgrade to Level 4 to unlock the Hall of Champions wing and boost prestige gain.",
                _ => "Museum is fully upgraded. Full legacy archive unlocked.",
            },
            ZoneGym => currentLevel switch
            {
                1 => "Upgrade to Level 2 to unlock strength training sessions and reduce injury risk.",
                2 => "Upgrade to Level 3 to access Olympic lifting platforms and power diagnostics.",
                3 => "Upgrade to Level 4 to unlock elite weight room and maximum strength ceiling.",
                _ => "Gym is fully upgraded. Maximum strength capacity available.",
            },
            ZoneRecovery => currentLevel switch
            {
                1 => "Upgrade to Level 2 to unlock ice bath and physiotherapy sessions.",
                2 => "Upgrade to Level 3 to access compression therapy and sleep optimisation coaching.",
                3 => "Upgrade to Level 4 to unlock cryo-chamber and elite recovery protocols.",
                _ => "Recovery Centre is fully upgraded. Peak restoration available.",
            },
            ZoneCoach => currentLevel switch
            {
                1 => "Upgrade to Level 2 to unlock weekly coaching reports and tactical event planning.",
                2 => "Upgrade to Level 3 to access a specialist sprint coach and race strategy analysis.",
                3 => "Upgrade to Level 4 to hire an Olympic head coach and unlock mental performance coaching.",
                _ => "Coaching HQ is fully upgraded. World-class coaching staff onboard.",
            },
            ZoneNutrition => currentLevel switch
            {
                1 => "Upgrade to Level 2 to unlock personalised meal plans and pre-race fuelling.",
                2 => "Upgrade to Level 3 to access legal supplement stacks and race-day nutrition protocols.",
                3 => "Upgrade to Level 4 to unlock elite sports dietitian and periodisation nutrition.",
                _ => "Nutrition Lab is fully upgraded. Elite fuelling science unlocked.",
            },
            ZoneTravel => currentLevel switch
            {
                1 => "Upgrade to Level 2 to reduce travel fatigue penalty and unlock continental travel.",
                2 => "Upgrade to Level 3 to access business-class travel and acclimatisation programmes.",
                3 => "Upgrade to Level 4 to unlock private charter travel and zero travel-load penalty.",
                _ => "Travel Desk is fully upgraded. Zero-fatigue global travel available.",
            },
            ZoneMedia => currentLevel switch
            {
                1 => "Upgrade to Level 2 to unlock press interviews and social media fan growth bonuses.",
                2 => "Upgrade to Level 3 to access broadcast sponsorship deals and fan engagement events.",
                3 => "Upgrade to Level 4 to unlock global broadcast rights and stadium naming opportunities.",
                _ => "Media Centre is fully upgraded. Global broadcast profile at maximum.",
            },
            _ => $"Upgrade zone '{zoneId}' to unlock new features.",
        };
    }

    /// Returns the level for a given zone ID from the corresponding state field.
    public static int GetZoneLevelFromState(string zoneId, WorldGameState state)
    {
        if (state == null) return 1;
        return zoneId switch
        {
            ZoneStadium   => state.stadiumTier,
            ZoneLab       => state.labLevel,
            ZoneShop      => state.sponsorLevel,   // shop progression tied to sponsor level
            ZoneMuseum    => Mathf.Max(1, state.podiumFinishes / 3),   // derived from podiums
            ZoneGym       => state.gymLevel,
            ZoneRecovery  => state.recoveryLevel,
            ZoneCoach     => state.coachOfficeLevel,
            ZoneNutrition => state.nutritionCenterLevel,
            ZoneTravel    => state.travelOfficeLevel,
            ZoneMedia     => state.mediaCenterLevel,
            _             => 1,
        };
    }

    // ── PRIVATE HELPERS ───────────────────────────────────────────────────────

    /// Maps a stadiumTier integer to the tier-string used by MeetTierColor.
    private static string TierIdFromStadiumLevel(int stadiumTier) => stadiumTier switch
    {
        >= 4 => "world",
        3    => "continental",
        2    => "national",
        _    => "local",
    };

    /// Sets a direct child of <paramref name="parent"/> named <paramref name="childName"/>
    /// active or inactive. Silently skips if the child does not exist.
    private static void SetChildActive(Transform parent, string childName, bool active)
    {
        var child = parent.Find(childName);
        if (child != null)
            child.gameObject.SetActive(active);
    }

    /// Returns the string with its first character upper-cased (e.g. "stadium" → "Stadium").
    private static string CapitaliseFirst(string s)
    {
        if (string.IsNullOrEmpty(s)) return s;
        return char.ToUpper(s[0]) + s.Substring(1);
    }
}
