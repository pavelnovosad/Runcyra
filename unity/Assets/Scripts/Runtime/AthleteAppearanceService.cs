using System;
using System.Collections.Generic;
using UnityEngine;

/// Manages athlete cosmetic identity, kit rarity, and appearance state.
/// Covers items 401-500 of the RunCyra upgrade plan.
public static class AthleteAppearanceService
{
    // -------------------------------------------------------------------------
    // KitDefinition
    // -------------------------------------------------------------------------

    public struct KitDefinition
    {
        public string id;
        public string displayName;
        public string rarity;           // common | rare | epic | championship
        public string tier;             // local | national | world
        public Color primaryColor;
        public Color accentColor;
        public bool isPerformance;
        public float timeBonusSeconds;
        public bool isSponsorExclusive;
        public bool isChampionshipLimited;
        public bool isNew;
    }

    // -------------------------------------------------------------------------
    // AppearanceSnapshot
    // -------------------------------------------------------------------------

    public class AppearanceSnapshot
    {
        public Color kitColor;
        public Color accentColor;
        public Color skinColor;
        public Color hairColor;
        public Color spikeColor;
        public int bibNumber;
        public float heightScale;
        public float bodyTypeScale;
        public float shoulderScale;
        public float hipScale;
        public float legScale;
    }

    // -------------------------------------------------------------------------
    // Palettes
    // -------------------------------------------------------------------------

    public static readonly Color[] SkinTones = new Color[6]
    {
        new Color(0.96f, 0.87f, 0.78f, 1f), // 0 - very light
        new Color(0.88f, 0.74f, 0.59f, 1f), // 1 - light
        new Color(0.75f, 0.57f, 0.40f, 1f), // 2 - medium light
        new Color(0.59f, 0.40f, 0.25f, 1f), // 3 - medium
        new Color(0.41f, 0.26f, 0.14f, 1f), // 4 - medium dark
        new Color(0.24f, 0.14f, 0.07f, 1f), // 5 - dark
    };

    public static readonly Color[] HairColors = new Color[8]
    {
        new Color(0.10f, 0.07f, 0.04f, 1f), // 0 - near black
        new Color(0.16f, 0.10f, 0.05f, 1f), // 1 - dark brown
        new Color(0.35f, 0.22f, 0.10f, 1f), // 2 - medium brown
        new Color(0.56f, 0.36f, 0.14f, 1f), // 3 - light brown
        new Color(0.74f, 0.56f, 0.22f, 1f), // 4 - dark blonde
        new Color(0.90f, 0.76f, 0.48f, 1f), // 5 - light blonde
        new Color(0.72f, 0.20f, 0.09f, 1f), // 6 - auburn red
        new Color(0.60f, 0.60f, 0.62f, 1f), // 7 - silver/grey
    };

    // -------------------------------------------------------------------------
    // Kit catalog
    // -------------------------------------------------------------------------

    private static readonly KitDefinition[] _kits = new KitDefinition[]
    {
        new KitDefinition
        {
            id = "aurora",
            displayName = "Aurora",
            rarity = "common",
            tier = "local",
            primaryColor  = new Color(0.18f, 0.84f, 1.00f, 1f),
            accentColor   = new Color(1.00f, 1.00f, 1.00f, 1f),
            isPerformance = false,
            timeBonusSeconds = 0f,
            isSponsorExclusive = false,
            isChampionshipLimited = false,
            isNew = false,
        },
        new KitDefinition
        {
            id = "circuit",
            displayName = "Circuit",
            rarity = "common",
            tier = "local",
            primaryColor  = new Color(0.96f, 0.32f, 0.14f, 1f),
            accentColor   = new Color(0.10f, 0.10f, 0.12f, 1f),
            isPerformance = false,
            timeBonusSeconds = 0f,
            isSponsorExclusive = false,
            isChampionshipLimited = false,
            isNew = false,
        },
        new KitDefinition
        {
            id = "volt",
            displayName = "Volt",
            rarity = "rare",
            tier = "national",
            primaryColor  = new Color(0.78f, 0.97f, 0.08f, 1f),
            accentColor   = new Color(0.08f, 0.08f, 0.10f, 1f),
            isPerformance = true,
            timeBonusSeconds = -0.04f,
            isSponsorExclusive = false,
            isChampionshipLimited = false,
            isNew = false,
        },
        new KitDefinition
        {
            id = "prism",
            displayName = "Prism",
            rarity = "rare",
            tier = "national",
            primaryColor  = new Color(0.60f, 0.22f, 0.92f, 1f),
            accentColor   = new Color(0.96f, 0.76f, 1.00f, 1f),
            isPerformance = false,
            timeBonusSeconds = 0f,
            isSponsorExclusive = false,
            isChampionshipLimited = false,
            isNew = true,
        },
        new KitDefinition
        {
            id = "phantom",
            displayName = "Phantom",
            rarity = "epic",
            tier = "national",
            primaryColor  = new Color(0.06f, 0.06f, 0.10f, 1f),
            accentColor   = new Color(0.34f, 0.90f, 0.82f, 1f),
            isPerformance = true,
            timeBonusSeconds = -0.06f,
            isSponsorExclusive = false,
            isChampionshipLimited = false,
            isNew = false,
        },
        new KitDefinition
        {
            id = "sponsor_apex",
            displayName = "Apex Sponsor",
            rarity = "epic",
            tier = "national",
            primaryColor  = new Color(0.94f, 0.18f, 0.36f, 1f),
            accentColor   = new Color(1.00f, 0.88f, 0.24f, 1f),
            isPerformance = true,
            timeBonusSeconds = -0.07f,
            isSponsorExclusive = true,
            isChampionshipLimited = false,
            isNew = false,
        },
        new KitDefinition
        {
            id = "zenith",
            displayName = "Zenith",
            rarity = "epic",
            tier = "world",
            primaryColor  = new Color(0.04f, 0.24f, 0.72f, 1f),
            accentColor   = new Color(0.86f, 0.86f, 0.86f, 1f),
            isPerformance = true,
            timeBonusSeconds = -0.08f,
            isSponsorExclusive = false,
            isChampionshipLimited = false,
            isNew = false,
        },
        new KitDefinition
        {
            id = "gold_standard",
            displayName = "Gold Standard",
            rarity = "championship",
            tier = "world",
            primaryColor  = new Color(0.96f, 0.76f, 0.12f, 1f),
            accentColor   = new Color(0.94f, 0.94f, 0.94f, 1f),
            isPerformance = true,
            timeBonusSeconds = -0.10f,
            isSponsorExclusive = false,
            isChampionshipLimited = true,
            isNew = false,
        },
    };

    // -------------------------------------------------------------------------
    // Body-type scale table
    // -------------------------------------------------------------------------

    private static void GetBodyTypeScales(string bodyType, out float shoulder, out float hip, out float leg)
    {
        bodyType ??= string.Empty;
        if (string.Equals(bodyType, "hurdler", StringComparison.OrdinalIgnoreCase))
        {
            shoulder = 1.05f; hip = 0.90f; leg = 1.06f;
        }
        else if (string.Equals(bodyType, "middle_distance", StringComparison.OrdinalIgnoreCase) ||
                 string.Equals(bodyType, "middledistance",  StringComparison.OrdinalIgnoreCase))
        {
            shoulder = 1.00f; hip = 0.92f; leg = 1.02f;
        }
        else // sprinter (default)
        {
            shoulder = 1.10f; hip = 0.94f; leg = 1.04f;
        }
    }

    // -------------------------------------------------------------------------
    // BuildSnapshot
    // -------------------------------------------------------------------------

    public static AppearanceSnapshot BuildSnapshot(WorldGameState state)
    {
        if (state == null) state = new WorldGameState();

        ValidateAppearanceState(state);

        var kit = GetKitDefinition(state.runnerKitKey);
        var kitColorFromState = IntToColor(state.runnerKitColorValue);
        var hairColorFromState = IntToColor(state.runnerHairColorValue);
        var spikeColorFromState = IntToColor(state.runnerSpikeColorValue);

        var skinIndex = Mathf.Clamp(state.runnerSkinToneIndex, 0, SkinTones.Length - 1);

        GetBodyTypeScales(state.runnerBodyType, out var shoulderScale, out var hipScale, out var legScale);

        return new AppearanceSnapshot
        {
            kitColor      = kitColorFromState,
            accentColor   = state.isPro ? new Color(1.00f, 0.88f, 0.30f, 1f) : kit.accentColor,
            skinColor     = SkinTones[skinIndex],
            hairColor     = hairColorFromState,
            spikeColor    = spikeColorFromState,
            bibNumber     = state.runnerBibNumber,
            heightScale   = Mathf.Clamp(state.runnerHeightScale, 0.85f, 1.15f),
            bodyTypeScale = 1.0f,
            shoulderScale = shoulderScale,
            hipScale      = hipScale,
            legScale      = legScale,
        };
    }

    // -------------------------------------------------------------------------
    // ApplySnapshotToMaterial
    // -------------------------------------------------------------------------

    public static void ApplySnapshotToMaterial(Material kitMat, Material skinMat, Material spikeMat, AppearanceSnapshot snap)
    {
        if (snap == null) return;

        if (kitMat != null)
        {
            kitMat.color = snap.kitColor;
            if (kitMat.HasProperty("_AccentColor"))
                kitMat.SetColor("_AccentColor", snap.accentColor);
        }

        if (skinMat != null)
        {
            // Photorealistic SSS skin shader takes _SkinBaseColor
            if (skinMat.HasProperty("_SkinBaseColor"))
            {
                skinMat.SetColor("_SkinBaseColor", snap.skinColor);
                // Derive shadow colour from base (multiply toward red)
                var shadow = new Color(snap.skinColor.r * 0.88f,
                                       snap.skinColor.g * 0.60f,
                                       snap.skinColor.b * 0.65f, 1f);
                if (skinMat.HasProperty("_SkinShadowColor"))
                    skinMat.SetColor("_SkinShadowColor", shadow);
            }
            else
            {
                skinMat.color = snap.skinColor;
            }
            if (skinMat.HasProperty("_HairColor"))
                skinMat.SetColor("_HairColor", snap.hairColor);
        }

        if (spikeMat != null)
        {
            spikeMat.color = snap.spikeColor;
        }
    }

    // -------------------------------------------------------------------------
    // ApplySnapshotToTransforms
    // -------------------------------------------------------------------------

    public static void ApplySnapshotToTransforms(Dictionary<string, Transform> parts, AppearanceSnapshot snap)
    {
        if (parts == null || snap == null) return;

        if (parts.TryGetValue("root", out var root) && root != null)
            root.localScale = Vector3.one * snap.heightScale;

        if (parts.TryGetValue("shoulder_l", out var sl) && sl != null)
            sl.localScale = new Vector3(snap.shoulderScale, 1f, 1f);

        if (parts.TryGetValue("shoulder_r", out var sr) && sr != null)
            sr.localScale = new Vector3(snap.shoulderScale, 1f, 1f);

        if (parts.TryGetValue("hip", out var hip) && hip != null)
            hip.localScale = new Vector3(snap.hipScale, 1f, snap.hipScale);

        if (parts.TryGetValue("leg_l", out var ll) && ll != null)
            ll.localScale = new Vector3(1f, snap.legScale, 1f);

        if (parts.TryGetValue("leg_r", out var lr) && lr != null)
            lr.localScale = new Vector3(1f, snap.legScale, 1f);
    }

    // -------------------------------------------------------------------------
    // Kit queries
    // -------------------------------------------------------------------------

    public static KitDefinition GetKitDefinition(string kitId)
    {
        kitId ??= string.Empty;
        for (var i = 0; i < _kits.Length; i++)
        {
            if (string.Equals(_kits[i].id, kitId, StringComparison.OrdinalIgnoreCase))
                return _kits[i];
        }
        return _kits[0]; // fallback to aurora
    }

    public static IEnumerable<KitDefinition> GetKitsForTier(string tier)
    {
        tier ??= string.Empty;
        for (var i = 0; i < _kits.Length; i++)
        {
            if (string.Equals(_kits[i].tier, tier, StringComparison.OrdinalIgnoreCase))
                yield return _kits[i];
        }
    }

    public static IEnumerable<KitDefinition> GetKitsForRarity(string rarity)
    {
        rarity ??= string.Empty;
        for (var i = 0; i < _kits.Length; i++)
        {
            if (string.Equals(_kits[i].rarity, rarity, StringComparison.OrdinalIgnoreCase))
                yield return _kits[i];
        }
    }

    // -------------------------------------------------------------------------
    // Formatting helpers
    // -------------------------------------------------------------------------

    public static string FormatBibLabel(int bibNumber)
    {
        return bibNumber.ToString();
    }

    public static Color GetPreviewBackdropColor(string rarity)
    {
        rarity ??= string.Empty;
        if (string.Equals(rarity, "rare", StringComparison.OrdinalIgnoreCase))
            return new Color(0.05f, 0.07f, 0.22f, 1f);   // dark blue
        if (string.Equals(rarity, "epic", StringComparison.OrdinalIgnoreCase))
            return new Color(0.10f, 0.04f, 0.22f, 1f);   // dark purple
        if (string.Equals(rarity, "championship", StringComparison.OrdinalIgnoreCase))
            return new Color(0.18f, 0.12f, 0.02f, 1f);   // dark gold
        return new Color(0.12f, 0.12f, 0.12f, 1f);       // common - dark gray
    }

    public static Color GetRimLightColor(string tier)
    {
        tier ??= string.Empty;
        if (string.Equals(tier, "diamond", StringComparison.OrdinalIgnoreCase))
            return new Color(0.72f, 0.92f, 1.00f, 1f);   // diamond — icy cyan-white
        if (string.Equals(tier, "world", StringComparison.OrdinalIgnoreCase))
            return new Color(0.96f, 0.76f, 0.12f, 1f);   // world — gold
        if (string.Equals(tier, "continental", StringComparison.OrdinalIgnoreCase))
            return new Color(0.96f, 0.55f, 0.10f, 1f);   // continental — warm orange
        if (string.Equals(tier, "national", StringComparison.OrdinalIgnoreCase))
            return new Color(0.60f, 0.80f, 1.00f, 1f);   // national — silver-blue
        return new Color(0.78f, 0.78f, 0.78f, 1f);       // local / regional — neutral
    }

    // -------------------------------------------------------------------------
    // ValidateAppearanceState
    // -------------------------------------------------------------------------

    public static void ValidateAppearanceState(WorldGameState state)
    {
        if (state == null) return;

        if (string.IsNullOrEmpty(state.runnerGender) ||
            (!string.Equals(state.runnerGender, "male", StringComparison.OrdinalIgnoreCase) &&
             !string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase)))
        {
            state.runnerGender = "male";
        }

        if (string.IsNullOrEmpty(state.runnerKitKey))
            state.runnerKitKey = "aurora";

        // Validate kit key exists
        var kitFound = false;
        for (var i = 0; i < _kits.Length; i++)
        {
            if (string.Equals(_kits[i].id, state.runnerKitKey, StringComparison.OrdinalIgnoreCase))
            {
                kitFound = true;
                break;
            }
        }
        if (!kitFound) state.runnerKitKey = "aurora";

        if (state.runnerSkinToneIndex < 0 || state.runnerSkinToneIndex >= SkinTones.Length)
            state.runnerSkinToneIndex = 1;

        var validBodyTypes = new[] { "sprinter", "middle_distance", "middledistance", "hurdler" };
        var bodyTypeValid = false;
        for (var i = 0; i < validBodyTypes.Length; i++)
        {
            if (string.Equals(state.runnerBodyType, validBodyTypes[i], StringComparison.OrdinalIgnoreCase))
            {
                bodyTypeValid = true;
                break;
            }
        }
        if (!bodyTypeValid) state.runnerBodyType = "sprinter";

        var validHairStyles = new[] { "short", "long", "braids", "ponytail" };
        var hairStyleValid = false;
        for (var i = 0; i < validHairStyles.Length; i++)
        {
            if (string.Equals(state.runnerHairStyle, validHairStyles[i], StringComparison.OrdinalIgnoreCase))
            {
                hairStyleValid = true;
                break;
            }
        }
        if (!hairStyleValid) state.runnerHairStyle = "short";

        if (state.runnerBibNumber <= 0 || state.runnerBibNumber > 9999)
            state.runnerBibNumber = 214;

        state.runnerHeightScale = Mathf.Clamp(state.runnerHeightScale, 0.85f, 1.15f);
        if (state.runnerHeightScale == 0f) state.runnerHeightScale = 1.0f;

        // Ensure ARGB colors have full alpha if they were zeroed out
        if (state.runnerKitColorValue == 0)
            state.runnerKitColorValue = unchecked((int)0xFF2ED6FF);
        if (state.runnerHairColorValue == 0)
            state.runnerHairColorValue = unchecked((int)0xFF2A211B);
        if (state.runnerSpikeColorValue == 0)
            state.runnerSpikeColorValue = unchecked((int)0xFFF3F5F7);
    }

    // -------------------------------------------------------------------------
    // Private helpers
    // -------------------------------------------------------------------------

    private static Color IntToColor(int argb)
    {
        var a = ((argb >> 24) & 0xFF) / 255f;
        var r = ((argb >> 16) & 0xFF) / 255f;
        var g = ((argb >>  8) & 0xFF) / 255f;
        var b = ((argb      ) & 0xFF) / 255f;
        return new Color(r, g, b, a);
    }
}
