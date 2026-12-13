using UnityEngine;
using RunCyra;

/// Manages stadium tier identity, architectural config, and procedural decoration.
/// Covers items 201-300 of the RunCyra upgrade plan.
public static class StadiumArchitectureService
{
    public struct StadiumConfig
    {
        public string tierId;
        public int tierLevel;
        public string displayName;
        public string atmosphere;
        public int seatingCapacity;
        public bool hasHospitalityGlazing;
        public bool hasFacadeFinSystem;
        public bool hasLEDRibbon;
        public bool hasFacadeSponsorBoards;
        public bool hasHaloLighting;
        public bool hasRoofBraces;
        public Color primarySeatColor;
        public Color secondarySeatColor;
        public Color facadeColor;
        public Color roofColor;
        public Color brandAccentColor;
        public int floodlightCount;
        public float floodlightIntensity;
        public float crowdDensity;
        public float concourseEmissive;
        public int sponsorBoardCount;
        public bool hasVomitoryRhythm;
        public int vomitoryCount;
        public float signageScale;
        public string venueNameLabel;
        public string tierBadgeLabel;
        public float brandingDensity;
    }

    // ---------------------------------------------------------------------------
    // Core factory
    // ---------------------------------------------------------------------------

    public static StadiumConfig BuildConfig(int stadiumTierLevel, string atmosphere)
    {
        var tier = Mathf.Clamp(stadiumTierLevel, 1, 5);
        var atmo = string.IsNullOrEmpty(atmosphere)
            ? GetAtmosphereForTier(tier)
            : atmosphere.ToLowerInvariant();

        return tier switch
        {
            1 => BuildLocalConfig(atmo),
            2 => BuildNationalConfig(atmo),
            3 => BuildContinentalConfig(atmo),
            4 => BuildWorldConfig(atmo),
            5 => BuildDiamondConfig(atmo),
            _ => BuildLocalConfig(atmo),
        };
    }

    // ---------------------------------------------------------------------------
    // String-tier factory (canonical 6-tier system: local→regional→national→continental→world→diamond)
    // ---------------------------------------------------------------------------

    /// <summary>
    /// Build a StadiumConfig from a canonical meet-tier string.
    /// Accepts: "local", "regional", "national", "continental", "world", "diamond".
    /// Use this in preference to <see cref="BuildConfig(int,string)"/> when the caller
    /// already holds a tier string (e.g. from WorldGameState.meetTier).
    /// </summary>
    public static StadiumConfig BuildConfigFromMeetTier(string meetTier, string atmosphere)
    {
        var tier = (meetTier ?? "local").ToLowerInvariant();
        // Map canonical tier string to the integer used by GetAtmosphereForTier (1-5 scale).
        var tierInt = tier switch
        {
            "local"       => 1,
            "regional"    => 1,   // same lighting mood as local (dusk)
            "national"    => 2,
            "continental" => 3,
            "world"       => 4,
            "diamond"     => 5,
            _             => 1,
        };
        var atmo = string.IsNullOrEmpty(atmosphere)
            ? GetAtmosphereForTier(tierInt)
            : atmosphere.ToLowerInvariant();

        var config = tier switch
        {
            "local"       => BuildLocalConfig(atmo),
            "regional"    => BuildRegionalConfig(atmo),
            "national"    => BuildNationalConfig(atmo),
            "continental" => BuildContinentalConfig(atmo),
            "world"       => BuildWorldConfig(atmo),
            "diamond"     => BuildDiamondConfig(atmo),
            _             => BuildLocalConfig(atmo),
        };

        // Patch tierLevel to match the 6-tier canonical index so callers can
        // compare configs from this method against canonical tier order.
        config.tierLevel = tier switch
        {
            "local"       => 1,
            "regional"    => 2,
            "national"    => 3,
            "continental" => 4,
            "world"       => 5,
            "diamond"     => 6,
            _             => 1,
        };
        config.tierId = tier == "_" ? "local" : tier;
        return config;
    }

    // ---------------------------------------------------------------------------
    // Tier builders
    // ---------------------------------------------------------------------------

    private static StadiumConfig BuildLocalConfig(string atmosphere)
    {
        return new StadiumConfig
        {
            tierId = "local",
            tierLevel = 1,
            displayName = "Local Athletics Track",
            atmosphere = atmosphere,
            seatingCapacity = 8000,
            hasHospitalityGlazing = false,
            hasFacadeFinSystem = false,
            hasLEDRibbon = false,
            hasFacadeSponsorBoards = false,
            hasHaloLighting = false,
            hasRoofBraces = false,
            primarySeatColor = new Color(0.55f, 0.58f, 0.62f),
            secondarySeatColor = new Color(0.42f, 0.44f, 0.47f),
            facadeColor = new Color(0.78f, 0.77f, 0.74f),
            roofColor = new Color(0.65f, 0.65f, 0.65f),
            brandAccentColor = new Color(0.20f, 0.45f, 0.72f),
            floodlightCount = atmosphere == "night" ? 4 : 0,
            floodlightIntensity = 0.55f,
            crowdDensity = 0.25f,
            concourseEmissive = 0.10f,
            sponsorBoardCount = 2,
            hasVomitoryRhythm = false,
            vomitoryCount = 4,
            signageScale = 0.70f,
            venueNameLabel = "LOCAL ATHLETICS TRACK",
            tierBadgeLabel = BuildTierBadgeLabel("local"),
            brandingDensity = 0.12f,
        };
    }

    private static StadiumConfig BuildRegionalConfig(string atmosphere)
    {
        return new StadiumConfig
        {
            tierId = "regional",
            tierLevel = 2,
            displayName = "Regional Athletics Stadium",
            atmosphere = atmosphere,
            seatingCapacity = 12000,
            hasHospitalityGlazing = false,
            hasFacadeFinSystem = false,
            hasLEDRibbon = false,
            hasFacadeSponsorBoards = false,
            hasHaloLighting = false,
            hasRoofBraces = false,
            primarySeatColor = new Color(0.28f, 0.54f, 0.30f),
            secondarySeatColor = new Color(0.58f, 0.60f, 0.58f),
            facadeColor = new Color(0.80f, 0.79f, 0.76f),
            roofColor = new Color(0.62f, 0.62f, 0.62f),
            brandAccentColor = new Color(0.15f, 0.50f, 0.25f),
            floodlightCount = atmosphere == "night" ? 6 : 0,
            floodlightIntensity = 0.62f,
            crowdDensity = 0.35f,
            concourseEmissive = 0.16f,
            sponsorBoardCount = 4,
            hasVomitoryRhythm = false,
            vomitoryCount = 6,
            signageScale = 0.75f,
            venueNameLabel = "REGIONAL ATHLETICS STADIUM",
            tierBadgeLabel = BuildTierBadgeLabel("regional"),
            brandingDensity = 0.20f,
        };
    }

    private static StadiumConfig BuildNationalConfig(string atmosphere)
    {
        return new StadiumConfig
        {
            tierId = "national",
            tierLevel = 2,
            displayName = "National Athletics Centre",
            atmosphere = atmosphere,
            seatingCapacity = 22000,
            hasHospitalityGlazing = true,
            hasFacadeFinSystem = false,
            hasLEDRibbon = true,
            hasFacadeSponsorBoards = false,
            hasHaloLighting = false,
            hasRoofBraces = true,
            primarySeatColor = new Color(0.15f, 0.35f, 0.68f),
            secondarySeatColor = new Color(0.82f, 0.82f, 0.82f),
            facadeColor = new Color(0.88f, 0.88f, 0.86f),
            roofColor = new Color(0.30f, 0.30f, 0.32f),
            brandAccentColor = new Color(0.92f, 0.72f, 0.10f),
            floodlightCount = atmosphere == "night" ? 8 : 0,
            floodlightIntensity = 0.72f,
            crowdDensity = 0.50f,
            concourseEmissive = 0.28f,
            sponsorBoardCount = 6,
            hasVomitoryRhythm = true,
            vomitoryCount = 8,
            signageScale = 0.85f,
            venueNameLabel = "NATIONAL ATHLETICS CENTRE",
            tierBadgeLabel = BuildTierBadgeLabel("national"),
            brandingDensity = 0.32f,
        };
    }

    private static StadiumConfig BuildContinentalConfig(string atmosphere)
    {
        return new StadiumConfig
        {
            tierId = "continental",
            tierLevel = 3,
            displayName = "Continental Athletics Arena",
            atmosphere = atmosphere,
            seatingCapacity = 45000,
            hasHospitalityGlazing = true,
            hasFacadeFinSystem = true,
            hasLEDRibbon = true,
            hasFacadeSponsorBoards = true,
            hasHaloLighting = false,
            hasRoofBraces = true,
            primarySeatColor = new Color(0.80f, 0.12f, 0.12f),
            secondarySeatColor = new Color(0.95f, 0.95f, 0.95f),
            facadeColor = new Color(0.22f, 0.22f, 0.24f),
            roofColor = new Color(0.18f, 0.18f, 0.20f),
            brandAccentColor = new Color(0.95f, 0.55f, 0.05f),
            floodlightCount = atmosphere == "night" ? 12 : 4,
            floodlightIntensity = 0.88f,
            crowdDensity = 0.72f,
            concourseEmissive = 0.48f,
            sponsorBoardCount = 14,
            hasVomitoryRhythm = true,
            vomitoryCount = 16,
            signageScale = 1.00f,
            venueNameLabel = "CONTINENTAL ATHLETICS ARENA",
            tierBadgeLabel = BuildTierBadgeLabel("continental"),
            brandingDensity = 0.58f,
        };
    }

    private static StadiumConfig BuildWorldConfig(string atmosphere)
    {
        return new StadiumConfig
        {
            tierId = "world",
            tierLevel = 4,
            displayName = "World Athletics Stadium",
            atmosphere = atmosphere,
            seatingCapacity = 80000,
            hasHospitalityGlazing = true,
            hasFacadeFinSystem = true,
            hasLEDRibbon = true,
            hasFacadeSponsorBoards = true,
            hasHaloLighting = true,
            hasRoofBraces = true,
            primarySeatColor = new Color(0.05f, 0.08f, 0.18f),
            secondarySeatColor = new Color(0.88f, 0.72f, 0.08f),
            facadeColor = new Color(0.12f, 0.12f, 0.15f),
            roofColor = new Color(0.10f, 0.10f, 0.12f),
            brandAccentColor = new Color(0.98f, 0.82f, 0.20f),
            floodlightCount = 16,
            floodlightIntensity = 1.05f,
            crowdDensity = 0.90f,
            concourseEmissive = 0.72f,
            sponsorBoardCount = 24,
            hasVomitoryRhythm = true,
            vomitoryCount = 28,
            signageScale = 1.15f,
            venueNameLabel = "WORLD ATHLETICS STADIUM",
            tierBadgeLabel = BuildTierBadgeLabel("world"),
            brandingDensity = 0.78f,
        };
    }

    private static StadiumConfig BuildDiamondConfig(string atmosphere)
    {
        return new StadiumConfig
        {
            tierId = "diamond",
            tierLevel = 5,
            displayName = "Diamond League Championship Venue",
            atmosphere = atmosphere,
            seatingCapacity = 80000,
            hasHospitalityGlazing = true,
            hasFacadeFinSystem = true,
            hasLEDRibbon = true,
            hasFacadeSponsorBoards = true,
            hasHaloLighting = true,
            hasRoofBraces = true,
            primarySeatColor = new Color(0.05f, 0.05f, 0.08f),
            secondarySeatColor = new Color(0.90f, 0.85f, 0.95f),
            facadeColor = new Color(0.08f, 0.08f, 0.12f),
            roofColor = new Color(0.06f, 0.06f, 0.10f),
            brandAccentColor = new Color(0.72f, 0.90f, 1.00f),
            floodlightCount = 20,
            floodlightIntensity = 1.30f,
            crowdDensity = 1.00f,
            concourseEmissive = 1.00f,
            sponsorBoardCount = 32,
            hasVomitoryRhythm = true,
            vomitoryCount = 36,
            signageScale = 1.25f,
            venueNameLabel = "DIAMOND LEAGUE CHAMPIONSHIP VENUE",
            tierBadgeLabel = BuildTierBadgeLabel("diamond"),
            brandingDensity = 1.00f,
        };
    }

    // ---------------------------------------------------------------------------
    // Scene application
    // ---------------------------------------------------------------------------

    public static void ApplyConfigToScene(StadiumConfig config, Transform stadiumRoot)
    {
        if (stadiumRoot == null)
        {
            GameLog.Warn("[StadiumArchitectureService] stadiumRoot is null; skipping scene application.");
            return;
        }

        ApplySeatColor(stadiumRoot, "SeatingLower", config.primarySeatColor);
        ApplySeatColor(stadiumRoot, "SeatingMiddle", config.secondarySeatColor);
        ApplySeatColor(stadiumRoot, "SeatingUpper",
            Color.Lerp(config.primarySeatColor, config.secondarySeatColor, 0.5f));

        ApplyMaterialColor(stadiumRoot, "Facade", "_BaseColor", config.facadeColor);
        ApplyMaterialColor(stadiumRoot, "RoofRing", "_BaseColor", config.roofColor);

        SetGameObjectActive(stadiumRoot, "LEDRibbon", config.hasLEDRibbon);
        if (config.hasLEDRibbon)
        {
            ApplyEmissiveIntensity(stadiumRoot, "LEDRibbon", config.concourseEmissive * 2.0f);
        }

        var floodlightArray = stadiumRoot.Find("FloodlightArray");
        if (floodlightArray != null)
        {
            floodlightArray.gameObject.SetActive(config.floodlightCount > 0);
            var lights = floodlightArray.GetComponentsInChildren<Light>(true);
            var lightsPerFloodlight = lights.Length > 0
                ? Mathf.Max(1, lights.Length / Mathf.Max(1, config.floodlightCount))
                : 0;
            for (var i = 0; i < lights.Length; i++)
            {
                var lightIndex = i / lightsPerFloodlight;
                lights[i].gameObject.SetActive(lightIndex < config.floodlightCount);
                lights[i].intensity = config.floodlightIntensity;
            }
        }

        for (var n = 0; n < 32; n++)
        {
            var boardName = $"SponsorBoard_{n + 1}";
            var board = stadiumRoot.Find(boardName);
            if (board == null)
            {
                continue;
            }

            board.gameObject.SetActive(n < config.sponsorBoardCount && config.hasFacadeSponsorBoards);
            if (n < config.sponsorBoardCount)
            {
                ApplyEmissiveIntensity(board, config.concourseEmissive);
            }
        }

        SetGameObjectActive(stadiumRoot, "HospitalityGlazing", config.hasHospitalityGlazing);
        SetGameObjectActive(stadiumRoot, "FacadeFinSystem", config.hasFacadeFinSystem);
        SetGameObjectActive(stadiumRoot, "HaloLighting", config.hasHaloLighting);
        SetGameObjectActive(stadiumRoot, "RoofBraces", config.hasRoofBraces);
        SetGameObjectActive(stadiumRoot, "VomitoryRhythm", config.hasVomitoryRhythm);

        ApplyMaterialColor(stadiumRoot, "BrandAccent", "_BaseColor", config.brandAccentColor);
        ApplyMaterialColor(stadiumRoot, "BrandAccent", "_EmissionColor",
            config.brandAccentColor * config.concourseEmissive);
    }

    // ---------------------------------------------------------------------------
    // Label builders
    // ---------------------------------------------------------------------------

    public static string BuildVenueNameLabel(StadiumConfig config, string meetName)
    {
        var venue = config.venueNameLabel.ToUpperInvariant();
        if (string.IsNullOrEmpty(meetName))
        {
            return venue;
        }

        return $"{venue} — {meetName.ToUpperInvariant()}";
    }

    public static string BuildLaneAssignmentLabel(int lane, string athleteName, int totalLanes)
    {
        var abbreviated = AbbreviateAthleteName(athleteName);
        return $"LANE {lane} | {abbreviated}";
    }

    public static string GetAtmosphereForTier(int tier)
    {
        return tier switch
        {
            1 => "dusk",
            2 => "day",
            3 => "day",
            4 => "night",
            5 => "night",
            _ => "day",
        };
    }

    public static string GetFinishGantryLabel(string meetTier, string round)
    {
        var tierUpper = (meetTier ?? "local").ToUpperInvariant();
        var roundUpper = (round ?? "final").ToUpperInvariant();
        return $"{tierUpper} ATHLETICS — {roundUpper}";
    }

    public static string GetStartGantryLabel(string eventName, string round)
    {
        var eventUpper = (eventName ?? "100M").ToUpperInvariant();
        var roundUpper = (round ?? "HEAT 1").ToUpperInvariant();
        return $"{eventUpper} — {roundUpper}";
    }

    public static bool ShouldShowSponsorBoards(StadiumConfig config)
    {
        return config.hasFacadeSponsorBoards && config.sponsorBoardCount > 0 && config.brandingDensity > 0.25f;
    }

    public static Color GetCrowdColorForTier(int tier, int section)
    {
        // Each tier has a dominant palette; section index adds variation.
        var baseColors = tier switch
        {
            1 => new[] { new Color(0.55f, 0.55f, 0.58f), new Color(0.48f, 0.50f, 0.54f), new Color(0.60f, 0.58f, 0.55f) },
            2 => new[] { new Color(0.20f, 0.40f, 0.72f), new Color(0.85f, 0.85f, 0.85f), new Color(0.18f, 0.32f, 0.60f) },
            3 => new[] { new Color(0.75f, 0.10f, 0.10f), new Color(0.95f, 0.92f, 0.88f), new Color(0.65f, 0.08f, 0.08f), new Color(0.90f, 0.55f, 0.05f) },
            4 => new[] { new Color(0.05f, 0.08f, 0.18f), new Color(0.88f, 0.72f, 0.08f), new Color(0.10f, 0.12f, 0.22f), new Color(0.95f, 0.85f, 0.20f) },
            5 => new[] { new Color(0.05f, 0.05f, 0.10f), new Color(0.88f, 0.85f, 0.95f), new Color(0.60f, 0.80f, 1.00f), new Color(0.12f, 0.08f, 0.20f), new Color(0.90f, 0.88f, 1.00f) },
            _ => new[] { new Color(0.55f, 0.55f, 0.55f) },
        };

        return baseColors[section % baseColors.Length];
    }

    public static string BuildTierBadgeLabel(string tierId)
    {
        return (tierId ?? "local").ToLowerInvariant() switch
        {
            "local"       => "LOCAL",
            "regional"    => "REGIONAL",
            "national"    => "NATIONAL",
            "continental" => "CONTINENTAL",
            "world"       => "WORLD",
            "diamond"     => "DIAMOND LEAGUE",
            _             => "LOCAL",
        };
    }

    // ---------------------------------------------------------------------------
    // Private helpers
    // ---------------------------------------------------------------------------

    private static string AbbreviateAthleteName(string fullName)
    {
        if (string.IsNullOrEmpty(fullName))
        {
            return "ATHLETE";
        }

        var parts = fullName.Trim().ToUpperInvariant().Split(' ');
        if (parts.Length == 1)
        {
            return parts[0];
        }

        return $"{parts[0][0]}. {parts[parts.Length - 1]}";
    }

    private static void SetGameObjectActive(Transform root, string childName, bool active)
    {
        var child = root.Find(childName);
        if (child != null)
        {
            child.gameObject.SetActive(active);
        }
    }

    private static void ApplySeatColor(Transform root, string childName, Color color)
    {
        var child = root.Find(childName);
        if (child == null)
        {
            return;
        }

        var renderers = child.GetComponentsInChildren<Renderer>(true);
        foreach (var r in renderers)
        {
            if (r.sharedMaterial == null)
            {
                continue;
            }

            var mat = r.material;
            if (mat.HasProperty("_BaseColor"))
            {
                mat.SetColor("_BaseColor", color);
            }
            else if (mat.HasProperty("_Color"))
            {
                mat.SetColor("_Color", color);
            }
        }
    }

    private static void ApplyMaterialColor(Transform root, string childName, string property, Color color)
    {
        var child = root.Find(childName);
        if (child == null)
        {
            return;
        }

        var renderers = child.GetComponentsInChildren<Renderer>(true);
        foreach (var r in renderers)
        {
            if (r.sharedMaterial != null && r.sharedMaterial.HasProperty(property))
            {
                r.material.SetColor(property, color);
            }
        }
    }

    private static void ApplyEmissiveIntensity(Transform root, string childName, float intensity)
    {
        var child = root.Find(childName);
        if (child == null)
        {
            return;
        }

        ApplyEmissiveIntensity(child, intensity);
    }

    private static void ApplyEmissiveIntensity(Transform target, float intensity)
    {
        var renderers = target.GetComponentsInChildren<Renderer>(true);
        foreach (var r in renderers)
        {
            if (r.sharedMaterial == null)
            {
                continue;
            }

            var mat = r.material;
            if (!mat.HasProperty("_EmissionColor"))
            {
                continue;
            }

            var baseEmission = mat.GetColor("_EmissionColor");
            var hdr = new Color(
                baseEmission.r * intensity,
                baseEmission.g * intensity,
                baseEmission.b * intensity,
                baseEmission.a);
            mat.SetColor("_EmissionColor", hdr);
            mat.EnableKeyword("_EMISSION");
        }
    }
}
