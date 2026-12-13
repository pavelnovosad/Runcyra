using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// PBR-calibrated material factory for RunCyra.
///
/// Provides singleton Material instances with our photorealistic shaders.
/// All materials are cached — calling Get* twice returns the same instance.
///
/// Shader path references (must match shader Name declarations):
///   RunCyra/TartanTrack_PBR
///   RunCyra/StadiumConcrete_PBR
///   RunCyra/AthleteSkin_SSS
///
/// For standard URP surfaces (steel, glass, rubber, plastic etc.) the
/// factory creates a URP/Lit material with correct PBR calibration.
///
/// Usage:
///   renderer.material = RealisticMaterialLibrary.TartanTrack();
///   RealisticMaterialLibrary.ApplyWetFactor(mat, 0.8f);
///   RealisticMaterialLibrary.SetWeatherAge(mat, 0.6f);
/// </summary>
public static class RealisticMaterialLibrary
{
    // ── Cache ──────────────────────────────────────────────────────────────────
    private static Material _tartanTrack;
    private static Material _stadiumConcrete;
    private static readonly Dictionary<(Color baseColor, Color shadowColor), Material> _skinMaterials = new();

    // Standard URP lit materials (keyed by surface type)
    private static readonly Dictionary<string, Material> _cache = new();

    // ── Shader name constants ──────────────────────────────────────────────────
    private const string ShaderTrack    = "RunCyra/TartanTrack_PBR";
    private const string ShaderConcrete = "RunCyra/StadiumConcrete_PBR";
    private const string ShaderSkin     = "RunCyra/AthleteSkin_SSS";
    private const string ShaderSteel    = "RunCyra/StadiumSteel_PBR";
    private const string ShaderURPLit   = "Universal Render Pipeline/Lit";

    // ── Accessors ──────────────────────────────────────────────────────────────

    /// Tartan athletics track — Voronoi granule surface, multi-lane stripes.
    public static Material TartanTrack(float weatherAge = 0.3f)
    {
        if (_tartanTrack != null) return _tartanTrack;
        var sh = Shader.Find(ShaderTrack);
        if (sh == null)
        {
            GameLog.Warn("[RealisticMaterialLibrary] Shader not found: " + ShaderTrack + " — using URP/Lit fallback");
            return _tartanTrack = _MakeUrpFallback("TartanTrack", new Color(0.62f, 0.12f, 0.06f), 0.82f, 0f);
        }
        _tartanTrack = new Material(sh) { name = "RunCyra_TartanTrack" };
        _tartanTrack.SetFloat("_WeatherAge",       0.05f);
        _tartanTrack.SetFloat("_Roughness",        0.78f);
        _tartanTrack.SetFloat("_GranuleScale",     520f);
        _tartanTrack.SetFloat("_GranuleDepth",     0.22f);
        _tartanTrack.SetFloat("_NormalStrength",   0.26f);
        _tartanTrack.SetFloat("_GrainStrength",    0.08f);
        _tartanTrack.SetColor("_BaseColor",        new Color(0.560f, 0.215f, 0.160f, 1f));
        _tartanTrack.SetColor("_TrackColor",       new Color(0.560f, 0.215f, 0.160f, 1f));
        _tartanTrack.SetColor("_LaneLineColor",    new Color(0.950f, 0.950f, 0.950f, 1f));
        _tartanTrack.SetFloat("_LaneWidth",        1.22f);   // IAAF lane = 1.22 m
        _tartanTrack.SetFloat("_LaneCount",        8f);
        _tartanTrack.SetFloat("_LaneLineWidth",    0f);
        _tartanTrack.SetFloat("_FinishLineWidth",  0f);
        _tartanTrack.SetFloat("_SpikeScuffAmount", 0.02f);
        _tartanTrack.SetFloat("_DustAmount",       0.01f);
        _tartanTrack.SetFloat("_WetFactor",        0f);
        _tartanTrack.SetFloat("_PuddleMask",       0f);
        return _tartanTrack;
    }

    /// Stadium cast-in-place concrete with weathering layers.
    public static Material StadiumConcrete(float weatherAge = 0.45f)
    {
        if (_stadiumConcrete != null) return _stadiumConcrete;
        var sh = Shader.Find(ShaderConcrete);
        if (sh == null)
        {
            GameLog.Warn("[RealisticMaterialLibrary] Shader not found: " + ShaderConcrete + " — using URP/Lit fallback");
            return _stadiumConcrete = _MakeUrpFallback("StadiumConcrete", new Color(0.72f, 0.70f, 0.68f), 0.88f, 0f);
        }
        _stadiumConcrete = new Material(sh) { name = "RunCyra_StadiumConcrete" };
        _stadiumConcrete.SetFloat("_WeatherAge",      0.05f);
        _stadiumConcrete.SetFloat("_Roughness",       0.68f);
        _stadiumConcrete.SetColor("_ConcreteColor",   new Color(0.780f, 0.790f, 0.810f, 1f));
        _stadiumConcrete.SetColor("_AggrColor1",      new Color(0.850f, 0.860f, 0.880f, 1f));
        _stadiumConcrete.SetColor("_AggrColor2",      new Color(0.680f, 0.690f, 0.710f, 1f));
        _stadiumConcrete.SetFloat("_AggrScale",       120f);
        _stadiumConcrete.SetFloat("_AggrDensity",     0.05f);
        _stadiumConcrete.SetFloat("_NormalScale",     0.2f);
        _stadiumConcrete.SetFloat("_MicroNormalStr",  0.08f);
        _stadiumConcrete.SetFloat("_RustAmount",      0.0f);
        _stadiumConcrete.SetFloat("_RustFrequency",   8f);
        _stadiumConcrete.SetColor("_RustColor",       new Color(0.55f, 0.25f, 0.08f, 1f));
        _stadiumConcrete.SetFloat("_WaterStainAmt",   0.0f);
        _stadiumConcrete.SetColor("_WaterStainColor", new Color(0.58f, 0.57f, 0.55f, 1f));
        _stadiumConcrete.SetFloat("_MossAmount",      0.0f);
        _stadiumConcrete.SetColor("_MossColor",       new Color(0.22f, 0.38f, 0.18f, 1f));
        _stadiumConcrete.SetFloat("_SootAmount",      0.0f);
        _stadiumConcrete.SetColor("_SootColor",       new Color(0.20f, 0.20f, 0.22f, 1f));
        _stadiumConcrete.SetFloat("_TieHoleSpacing",  3.0f);
        _stadiumConcrete.SetFloat("_TieHoleRadius",   0.0f);
        _stadiumConcrete.SetFloat("_JointSpacing",    6.0f);
        _stadiumConcrete.SetFloat("_JointWidth",      0.005f);
        _stadiumConcrete.SetFloat("_WetFactor",       0f);
        return _stadiumConcrete;
    }

    /// Athlete skin with pre-integrated SSS, pore + wrinkle detail.
    public static Material AthleteSkin(Color baseColor = default, Color shadowColor = default)
    {
        if (baseColor == default)   baseColor   = new Color(0.82f, 0.62f, 0.48f, 1f);
        if (shadowColor == default) shadowColor = new Color(0.72f, 0.38f, 0.30f, 1f);

        var key = (baseColor, shadowColor);
        if (_skinMaterials.TryGetValue(key, out var cachedMat) && cachedMat != null)
        {
            return cachedMat;
        }

        var sh = Shader.Find(ShaderSkin);
        if (sh == null)
        {
            GameLog.Warn("[RealisticMaterialLibrary] Shader not found: " + ShaderSkin + " — using URP/Lit fallback");
            return _skinMaterials[key] = _MakeUrpFallback("AthleteSkin", baseColor, 0.58f, 0f);
        }

        var material = new Material(sh) { name = $"AthletePart_AthleteSkin_{ColorUtility.ToHtmlStringRGBA(baseColor)}" };
        material.SetColor("_SkinBaseColor",   baseColor);
        material.SetColor("_SkinShadowColor", shadowColor);
        // Lower SSS so the reddish dermal scatter colour doesn't pool into blotches
        // on the curved crown/forehead of the sculpted head under grazing light.
        material.SetFloat("_SkinSSS",         0.12f);
        material.SetFloat("_SSSRadius",        0.35f);
        material.SetFloat("_PoreScale",        320f);
        material.SetFloat("_PoreStrength",     0.06f);
        material.SetFloat("_WrinkleScale",     25f);
        material.SetFloat("_WrinkleStrength",  0.03f);
        material.SetFloat("_DetailNormalStr",  0.12f);
        material.SetFloat("_Smoothness",       0.55f);
        material.SetFloat("_SpecularA",        0.040f);
        material.SetFloat("_SpecWidth",        0.20f);
        material.SetFloat("_TanStrength",      0.05f);
        material.SetFloat("_SweatAmount",      0f);
        material.SetFloat("_SweatStreakScale", 60f);
        material.SetFloat("_SweatGlossBoost",  0.20f);
        material.SetColor("_LipColor",         new Color(0.75f, 0.40f, 0.35f, 1f));

        _skinMaterials[key] = material;
        return material;
    }

    // ── Standard URP/Lit surface presets ──────────────────────────────────────

    private static Material _steelHotRolled;
    private static Material _steelGalvanised;

    /// Hot-rolled structural steel (stadium girders, I-beams, light masts).
    public static Material HotRolledSteel(float weatherAge = 0.3f)
    {
        if (_steelHotRolled != null) return _steelHotRolled;
        var sh = Shader.Find(ShaderSteel);
        if (sh == null) return _steelHotRolled = _MakeUrpFallback("HotRolledSteel",
            new Color(0.58f, 0.59f, 0.60f), 0.32f, 0.88f);
        _steelHotRolled = new Material(sh) { name = "RunCyra_HotRolledSteel" };
        _steelHotRolled.SetColor("_SteelColor",    new Color(0.55f, 0.56f, 0.57f, 1f));
        _steelHotRolled.SetFloat("_Metallic",      0.88f);
        _steelHotRolled.SetFloat("_Roughness",     0.32f);
        _steelHotRolled.SetFloat("_AnisotropyStr", 0.55f);
        _steelHotRolled.SetFloat("_SteelType",     0f);  // HotRolled
        _steelHotRolled.SetFloat("_WeatherAge",    weatherAge);
        _steelHotRolled.SetFloat("_WeldAmount",    0.6f);
        _steelHotRolled.SetFloat("_RustEdgeAmount",0.4f);
        _steelHotRolled.SetFloat("_WetFactor",     0f);
        return _steelHotRolled;
    }

    /// Galvanised steel (barriers, handrails, perimeter fencing).
    public static Material GalvanisedSteel(float weatherAge = 0.2f)
    {
        if (_steelGalvanised != null) return _steelGalvanised;
        var sh = Shader.Find(ShaderSteel);
        if (sh == null) return _steelGalvanised = _MakeUrpFallback("GalvanisedSteel",
            new Color(0.65f, 0.66f, 0.67f), 0.35f, 0.82f);
        _steelGalvanised = new Material(sh) { name = "RunCyra_GalvanisedSteel" };
        _steelGalvanised.SetFloat("_SteelType",     1f);  // Galvanised
        _steelGalvanised.SetFloat("_GalvaniseScale",12f);
        _steelGalvanised.SetFloat("_WeatherAge",    weatherAge);
        _steelGalvanised.SetFloat("_WetFactor",     0f);
        return _steelGalvanised;
    }

    /// Painted steel (sponsor hoardings frame, seating supports).
    public static Material PaintedSteel(Color paintColor, float weatherAge = 0.3f)
    {
        string key = $"painted_steel_{paintColor.r:F2}_{paintColor.b:F2}";
        return _GetOrMake(key, () =>
        {
            var sh = Shader.Find(ShaderSteel);
            if (sh == null) return _MakeUrpFallback("PaintedSteel", paintColor, 0.65f, 0f);
            var m = new Material(sh) { name = "RunCyra_PaintedSteel" };
            m.SetFloat("_SteelType",    2f);  // Painted
            m.SetColor("_PaintColor",   paintColor);
            m.SetFloat("_PaintRoughness", 0.65f);
            m.SetFloat("_WeatherAge",   weatherAge);
            m.SetFloat("_WetFactor",    0f);
            return m;
        });
    }

    /// Brushed anodised aluminium (starting blocks frame, seat rails).
    public static Material BrushedAluminium()  => _GetOrMake("brushed_aluminium",  () =>
    {
        var m = _MakeUrpFallback("BrushedAluminium", new Color(0.72f, 0.72f, 0.70f), 0.30f, 0.90f);
        return m;
    });

    /// ETFE/glass (arena roof panels).
    public static Material ETFEGlass()         => _GetOrMake("etfe_glass", () =>
    {
        var sh = Shader.Find(ShaderURPLit);
        var m = new Material(sh) { name = "RunCyra_ETFEGlass" };
        m.SetFloat("_Surface", 1);          // transparent
        m.SetFloat("_Blend",   0);          // alpha blending
        m.SetFloat("_AlphaClip", 0);
        m.SetColor("_BaseColor",   new Color(0.78f, 0.84f, 0.88f, 0.15f));
        m.SetFloat("_Metallic",    0f);
        m.SetFloat("_Smoothness",  0.98f);
        m.renderQueue = 3000;
        m.SetShaderPassEnabled("ShadowCaster", false);
        return m;
    });

    /// Rubber handrail / equipment grip.
    public static Material Rubber()            => _GetOrMake("rubber", () =>
        _MakeUrpFallback("Rubber", new Color(0.12f, 0.12f, 0.12f), 0.90f, 0f));

    /// High-gloss sponsor hoarding board (LED emissive surface).
    public static Material SponsorBoard(Color brandColor)
    {
        string key = $"sponsor_{brandColor.r:F2}_{brandColor.g:F2}_{brandColor.b:F2}";
        return _GetOrMake(key, () =>
        {
            var sh = Shader.Find(ShaderURPLit);
            var m = new Material(sh) { name = "RunCyra_SponsorBoard" };
            m.SetColor("_BaseColor",    Color.white);
            m.SetFloat("_Metallic",     0f);
            m.SetFloat("_Smoothness",   0.60f);
            m.SetColor("_EmissionColor", brandColor * 1.8f);
            m.EnableKeyword("_EMISSION");
            m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
            return m;
        });
    }

    /// Synthetic nylon running kit.
    public static Material AthleticsKit(Color primaryColor, Color secondaryColor)
    {
        string key = $"kit_{primaryColor.r:F2}{primaryColor.b:F2}_{secondaryColor.g:F2}";
        return _GetOrMake(key, () =>
        {
            var sh = Shader.Find(ShaderURPLit);
            var m = new Material(sh) { name = "RunCyra_AthleticsKit" };
            m.SetColor("_BaseColor",  primaryColor);
            m.SetFloat("_Metallic",   0f);
            m.SetFloat("_Smoothness", 0.35f);
            return m;
        });
    }

    // ── Wet/weather modifiers ──────────────────────────────────────────────────

    /// Drive _WetFactor on any of our custom shaders at runtime.
    public static void ApplyWetFactor(Material mat, float t)
    {
        if (mat == null) return;
        t = Mathf.Clamp01(t);
        if (mat.HasFloat("_WetFactor"))    mat.SetFloat("_WetFactor",  t);
        if (mat.HasFloat("_PuddleMask"))   mat.SetFloat("_PuddleMask", Mathf.Clamp01(t - 0.3f) / 0.7f);
        // For URP/Lit fallbacks: darken + increase smoothness
        if (!mat.HasFloat("_WetFactor") && mat.HasFloat("_Smoothness"))
        {
            float base_sm = mat.GetFloat("_Smoothness");
            mat.SetFloat("_Smoothness", Mathf.Lerp(base_sm, Mathf.Min(base_sm + 0.35f, 0.98f), t));
            var c = mat.GetColor("_BaseColor");
            mat.SetColor("_BaseColor", Color.Lerp(c, c * 0.65f, t * 0.7f));
        }
    }

    /// Drive weathering age on concrete / track.
    public static void SetWeatherAge(Material mat, float age)
    {
        if (mat == null) return;
        if (mat.HasFloat("_WeatherAge")) mat.SetFloat("_WeatherAge", Mathf.Clamp01(age));
    }

    /// Apply athlete skin tone from WorldGameState index (0-7).
    public static void ApplySkinTone(Material mat, int toneIndex)
    {
        if (mat == null) return;
        // Fitzpatrick scale approximation (Type I → Type VI + 2 extras)
        var bases = new Color[]
        {
            new Color(0.96f, 0.82f, 0.72f),  // 0 Type I (very fair)
            new Color(0.90f, 0.74f, 0.60f),  // 1 Type II (fair)
            new Color(0.82f, 0.63f, 0.48f),  // 2 Type III (medium)
            new Color(0.72f, 0.52f, 0.36f),  // 3 Type IV (olive)
            new Color(0.55f, 0.37f, 0.24f),  // 4 Type V (brown)
            new Color(0.35f, 0.22f, 0.14f),  // 5 Type VI (dark brown)
            new Color(0.22f, 0.13f, 0.08f),  // 6 Type VI deep
            new Color(0.78f, 0.55f, 0.40f),  // 7 medium-warm
        };
        var shadows = new Color[]
        {
            new Color(0.82f, 0.60f, 0.52f),
            new Color(0.76f, 0.50f, 0.40f),
            new Color(0.72f, 0.38f, 0.30f),
            new Color(0.58f, 0.30f, 0.22f),
            new Color(0.42f, 0.22f, 0.16f),
            new Color(0.28f, 0.14f, 0.10f),
            new Color(0.18f, 0.09f, 0.06f),
            new Color(0.62f, 0.36f, 0.28f),
        };
        int i = Mathf.Clamp(toneIndex, 0, bases.Length - 1);
        if (mat.HasColor("_SkinBaseColor"))   mat.SetColor("_SkinBaseColor",   bases[i]);
        if (mat.HasColor("_SkinShadowColor")) mat.SetColor("_SkinShadowColor", shadows[i]);
        // URP/Lit fallback
        if (mat.HasColor("_BaseColor") && !mat.HasColor("_SkinBaseColor"))
            mat.SetColor("_BaseColor", bases[i]);
    }

    /// Apply sweat level to athlete skin material.
    public static void ApplySweat(Material mat, float amount)
    {
        if (mat == null) return;
        amount = Mathf.Clamp01(amount);
        if (mat.HasFloat("_SweatAmount")) mat.SetFloat("_SweatAmount", amount);
        if (mat.HasFloat("_Smoothness") && !mat.HasFloat("_SweatAmount"))
            mat.SetFloat("_Smoothness", Mathf.Lerp(0.42f, 0.72f, amount));
    }

    // ── Internal helpers ───────────────────────────────────────────────────────
    private static Material _GetOrMake(string key, System.Func<Material> factory)
    {
        if (_cache.TryGetValue(key, out var cached) && cached != null) return cached;
        var m = factory();
        _cache[key] = m;
        return m;
    }

    private static Material _MakeUrpFallback(string name, Color baseColor, float roughness, float metallic)
    {
        var sh = Shader.Find(ShaderURPLit);
        if (sh == null) sh = Shader.Find("Standard");
        var m = new Material(sh) { name = "RunCyra_" + name };
        m.SetColor("_BaseColor",  baseColor);
        m.SetFloat("_Metallic",   metallic);
        m.SetFloat("_Smoothness", 1f - roughness);
        return m;
    }
}
