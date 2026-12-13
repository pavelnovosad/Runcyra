using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

/// Calibrated weather states and lighting presets for RunCyra.
/// Drives URP Volume, fog, ambient, and directional light.
/// Covers items 301-400 of the RunCyra upgrade plan.
public static class WeatherLightingPresetService
{
    public struct LightingPreset
    {
        public string weatherId;
        public string displayName;
        public Color skyColor;
        public Color horizonColor;
        public Color groundColor;
        public float ambientIntensity;
        public Color directionalLightColor;
        public float directionalIntensity;
        public Vector3 directionalRotation;
        public Color fogColor;
        public float fogDensity;
        public float bloomIntensity;
        public float vignetteIntensity;
        public float vignetteRadius;
        public Color colorFilterColor;
        public float saturation;
        public float contrast;
        public float temperature;
        public bool isNight;
        public bool isDusk;
        public bool enableRainParticles;
        public bool enableColdBreath;
        public bool enableHeatHaze;
        public bool enableWetSheen;
        public float rainIntensityScale;
        public float heatHazeScale;
        public float shadowSoftness;
        public float shadowDistance;
        public float floodlightIntensity;
        public float transitionDuration;
    }

    // ---------------------------------------------------------------------------
    // Preset lookup
    // ---------------------------------------------------------------------------

    public static LightingPreset GetPreset(string weatherId, string atmosphere)
    {
        var weather = (weatherId ?? "clear").ToLowerInvariant();
        var atmo = (atmosphere ?? "day").ToLowerInvariant();

        return (weather, atmo) switch
        {
            ("clear", "day")    => ClearDay(),
            ("clear", "dusk")   => ClearDusk(),
            ("clear", "night")  => ClearNight(),
            ("clear", "golden_hour") => ClearGoldenHour(),
            ("rain", "day")     => RainDay(),
            ("rain", "night")   => RainNight(),
            ("cold", "day")     => ColdDay(),
            ("hot", "day")      => HotDay(),
            ("overcast", "day") => OvercastDay(),

            // Reasonable fallbacks for atmosphere mismatches
            (_, "golden_hour")  => ClearGoldenHour(),
            ("rain", "dusk")    => RainDay(),
            ("cold", "night")   => ClearNight(),
            ("hot", "night")    => ClearNight(),
            ("overcast", "night") => ClearNight(),
            ("overcast", "dusk")  => ClearDusk(),

            _ => ClearDay(),
        };
    }

    public static LightingPreset GetPreset(WorldGameState state)
    {
        if (state == null)
        {
            return ClearDay();
        }

        return GetPreset(state.currentWeather, state.initialAtmosphere);
    }

    // ---------------------------------------------------------------------------
    // Scene application
    // ---------------------------------------------------------------------------

    public static void ApplyPresetToScene(LightingPreset preset, Light directionalLight, Camera mainCamera)
    {
        // Ambient. If the real HDRI sky material is available, drive ambient AND
        // reflections image-based from it (photographic light) — the big realism win;
        // otherwise fall back to the trilight gradient.
        var hdriSky = Resources.Load<Material>("Materials/StadiumSky");
        if (hdriSky != null)
        {
            RenderSettings.skybox = hdriSky;
            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Skybox;
            RenderSettings.ambientIntensity = Mathf.Max(0.85f, preset.ambientIntensity);
            RenderSettings.defaultReflectionMode = UnityEngine.Rendering.DefaultReflectionMode.Skybox;
            RenderSettings.reflectionIntensity = 1f;
        }
        else
        {
            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = preset.skyColor * preset.ambientIntensity;
            RenderSettings.ambientEquatorColor = preset.horizonColor * preset.ambientIntensity;
            RenderSettings.ambientGroundColor = preset.groundColor * preset.ambientIntensity;
            RenderSettings.ambientIntensity = preset.ambientIntensity;
        }

        // Fog
        RenderSettings.fog = preset.fogDensity > 0f;
        RenderSettings.fogColor = preset.fogColor;
        RenderSettings.fogMode = FogMode.Exponential;
        RenderSettings.fogDensity = preset.fogDensity;

        // Directional light — soft shadows are non-negotiable for a grounded,
        // real-world look (objects without contact shadows read as floating).
        if (directionalLight != null)
        {
            directionalLight.color = preset.directionalLightColor;
            directionalLight.intensity = preset.directionalIntensity;
            directionalLight.transform.rotation = Quaternion.Euler(preset.directionalRotation);
            directionalLight.shadows = LightShadows.Soft;
            directionalLight.shadowStrength = Mathf.Clamp01(preset.shadowSoftness);
            // The procedural skybox derives its colours from RenderSettings.sun —
            // without this a stray authored light keeps the sky at sunset pink.
            RenderSettings.sun = directionalLight;
#if UNITY_2022_2_OR_NEWER
            directionalLight.shadowBias = Mathf.Lerp(0.05f, 0.15f, preset.shadowSoftness);
#endif
        }

        // Camera background colour approximation (no PP volume required)
        if (mainCamera != null)
        {
            mainCamera.backgroundColor = preset.skyColor;
        }

        // Shadow distance via QualitySettings
        QualitySettings.shadowDistance = preset.shadowDistance;

        // Rebuild the ambient probe now — without this the previous environment
        // (e.g. the authored dusk) keeps tinting every surface until the GI
        // system gets around to refreshing it.
        DynamicGI.UpdateEnvironment();

        // Broadcast calibrated physical Lux levels for PBR shaders
        float mainLux = preset.isNight ? 2500f : (preset.isDusk ? 85000f : 100000f);
        float ambientLux = preset.isNight ? 800f : (preset.isDusk ? 18000f : 25000f);
        float todAlpha = preset.isNight ? 1.0f : (preset.isDusk ? 0.5f : 0.0f);

        Shader.SetGlobalFloat("_MainLightLux", mainLux);
        Shader.SetGlobalFloat("_AmbientLux", ambientLux);
        Shader.SetGlobalFloat("_TimeOfDayAlpha", todAlpha);

        EnsureGlobalGradingVolume(preset);
    }

    /// <summary>
    /// Photographic colour response: ACES tonemapping plus a touch of contrast,
    /// saturation and vignette. Raw linear output is the biggest "CG flatness"
    /// tell — every real photo has a film/sensor curve.
    /// </summary>
    private static void EnsureGlobalGradingVolume(LightingPreset preset)
    {
        var go = GameObject.Find("GlobalGradingVolume");
        Volume volume;
        if (go == null)
        {
            go = new GameObject("GlobalGradingVolume");
            volume = go.AddComponent<Volume>();
            volume.isGlobal = true;
            volume.priority = 10f;

            var profile = ScriptableObject.CreateInstance<VolumeProfile>();
            var tonemapping = profile.Add<Tonemapping>(true);
            tonemapping.mode.Override(TonemappingMode.ACES);
            var adjust = profile.Add<ColorAdjustments>(true);
            adjust.contrast.Override(12f);
            adjust.saturation.Override(8f);
            var vignette = profile.Add<Vignette>(true);
            vignette.intensity.Override(0.16f);
            vignette.smoothness.Override(0.42f);
            volume.profile = profile;
        }
        else
        {
            volume = go.GetComponent<Volume>();
        }

        if (volume != null && volume.profile != null &&
            volume.profile.TryGet<ColorAdjustments>(out var colorAdjustments))
        {
            // Preset-driven mood: warmer finish-light, cooler overcast etc.
            colorAdjustments.colorFilter.Override(preset.colorFilterColor == default ? Color.white : preset.colorFilterColor);
            colorAdjustments.saturation.Override(Mathf.Clamp(preset.saturation * 0.2f + 8f, -20f, 25f));
        }
    }

    // ---------------------------------------------------------------------------
    // Interpolation
    // ---------------------------------------------------------------------------

    public static LightingPreset LerpPreset(LightingPreset from, LightingPreset to, float t)
    {
        t = Mathf.Clamp01(t);
        return new LightingPreset
        {
            weatherId = t < 0.5f ? from.weatherId : to.weatherId,
            displayName = t < 0.5f ? from.displayName : to.displayName,
            skyColor = Color.Lerp(from.skyColor, to.skyColor, t),
            horizonColor = Color.Lerp(from.horizonColor, to.horizonColor, t),
            groundColor = Color.Lerp(from.groundColor, to.groundColor, t),
            ambientIntensity = Mathf.Lerp(from.ambientIntensity, to.ambientIntensity, t),
            directionalLightColor = Color.Lerp(from.directionalLightColor, to.directionalLightColor, t),
            directionalIntensity = Mathf.Lerp(from.directionalIntensity, to.directionalIntensity, t),
            directionalRotation = Vector3.Lerp(from.directionalRotation, to.directionalRotation, t),
            fogColor = Color.Lerp(from.fogColor, to.fogColor, t),
            fogDensity = Mathf.Lerp(from.fogDensity, to.fogDensity, t),
            bloomIntensity = Mathf.Lerp(from.bloomIntensity, to.bloomIntensity, t),
            vignetteIntensity = Mathf.Lerp(from.vignetteIntensity, to.vignetteIntensity, t),
            vignetteRadius = Mathf.Lerp(from.vignetteRadius, to.vignetteRadius, t),
            colorFilterColor = Color.Lerp(from.colorFilterColor, to.colorFilterColor, t),
            saturation = Mathf.Lerp(from.saturation, to.saturation, t),
            contrast = Mathf.Lerp(from.contrast, to.contrast, t),
            temperature = Mathf.Lerp(from.temperature, to.temperature, t),
            isNight = t < 0.5f ? from.isNight : to.isNight,
            isDusk = t < 0.5f ? from.isDusk : to.isDusk,
            enableRainParticles = t < 0.5f ? from.enableRainParticles : to.enableRainParticles,
            enableColdBreath = t < 0.5f ? from.enableColdBreath : to.enableColdBreath,
            enableHeatHaze = t < 0.5f ? from.enableHeatHaze : to.enableHeatHaze,
            enableWetSheen = t < 0.5f ? from.enableWetSheen : to.enableWetSheen,
            rainIntensityScale = Mathf.Lerp(from.rainIntensityScale, to.rainIntensityScale, t),
            heatHazeScale = Mathf.Lerp(from.heatHazeScale, to.heatHazeScale, t),
            shadowSoftness = Mathf.Lerp(from.shadowSoftness, to.shadowSoftness, t),
            shadowDistance = Mathf.Lerp(from.shadowDistance, to.shadowDistance, t),
            floodlightIntensity = Mathf.Lerp(from.floodlightIntensity, to.floodlightIntensity, t),
            transitionDuration = Mathf.Lerp(from.transitionDuration, to.transitionDuration, t),
        };
    }

    // ---------------------------------------------------------------------------
    // Derived / contextual presets
    // ---------------------------------------------------------------------------

    public static LightingPreset GetPreRaceFocusPreset(LightingPreset basePreset)
    {
        var p = basePreset;
        p.displayName = basePreset.displayName + " (Pre-Race Focus)";
        p.vignetteIntensity = Mathf.Clamp01(basePreset.vignetteIntensity + 0.15f);
        p.vignetteRadius = Mathf.Clamp(basePreset.vignetteRadius - 0.08f, 0.20f, 1.00f);
        p.temperature = basePreset.temperature + 5f;
        p.ambientIntensity = basePreset.ambientIntensity * 0.88f;
        p.directionalIntensity = basePreset.directionalIntensity * 0.92f;
        p.bloomIntensity = basePreset.bloomIntensity * 0.85f;
        p.transitionDuration = 1.2f;
        return p;
    }

    public static LightingPreset GetFinishCelebrationPreset(LightingPreset basePreset, bool isPersonalBest, bool isWin)
    {
        var p = basePreset;
        p.displayName = basePreset.displayName + " (Finish Celebration)";
        p.bloomIntensity = basePreset.bloomIntensity + (isWin ? 0.60f : isPersonalBest ? 0.35f : 0.15f);
        p.vignetteIntensity = Mathf.Max(0f, basePreset.vignetteIntensity - 0.05f);
        p.ambientIntensity = basePreset.ambientIntensity * (isWin ? 1.25f : 1.10f);

        if (isWin)
        {
            // Push colour filter toward gold
            p.colorFilterColor = Color.Lerp(basePreset.colorFilterColor, new Color(1.00f, 0.88f, 0.30f), 0.55f);
            p.temperature = basePreset.temperature + 18f;
            p.saturation = Mathf.Clamp(basePreset.saturation + 20f, -100f, 100f);
        }
        else if (isPersonalBest)
        {
            p.colorFilterColor = Color.Lerp(basePreset.colorFilterColor, new Color(0.90f, 0.95f, 1.00f), 0.30f);
            p.temperature = basePreset.temperature + 8f;
            p.saturation = Mathf.Clamp(basePreset.saturation + 10f, -100f, 100f);
        }

        p.transitionDuration = 0.60f;
        return p;
    }

    public static LightingPreset GetRecordBreakPreset(LightingPreset basePreset)
    {
        var p = basePreset;
        p.displayName = basePreset.displayName + " (Record Break)";
        p.bloomIntensity = Mathf.Min(basePreset.bloomIntensity + 1.20f, 2.50f);
        p.colorFilterColor = Color.Lerp(basePreset.colorFilterColor, Color.white, 0.70f);
        p.temperature = basePreset.temperature + 30f;
        p.saturation = Mathf.Clamp(basePreset.saturation + 35f, -100f, 100f);
        p.ambientIntensity = basePreset.ambientIntensity * 1.50f;
        p.directionalIntensity = basePreset.directionalIntensity * 1.40f;
        p.vignetteIntensity = Mathf.Max(0f, basePreset.vignetteIntensity - 0.10f);
        p.transitionDuration = 0.25f;
        return p;
    }

    public static LightingPreset GetWorldFinalsPreset(LightingPreset basePreset)
    {
        var p = basePreset;
        p.displayName = basePreset.displayName + " (World Finals)";
        p.isNight = true;
        p.isDusk = false;
        p.floodlightIntensity = Mathf.Max(basePreset.floodlightIntensity, 1.30f);
        p.bloomIntensity = Mathf.Clamp(basePreset.bloomIntensity + 0.45f, 0.45f, 2.00f);
        p.skyColor = Color.Lerp(basePreset.skyColor, new Color(0.04f, 0.04f, 0.10f), 0.80f);
        p.horizonColor = Color.Lerp(basePreset.horizonColor, new Color(0.08f, 0.06f, 0.18f), 0.70f);
        p.ambientIntensity = Mathf.Clamp(basePreset.ambientIntensity * 0.70f + 0.20f, 0.30f, 1.80f);
        p.directionalIntensity = Mathf.Max(basePreset.directionalIntensity * 0.40f, 0.10f);
        p.colorFilterColor = Color.Lerp(basePreset.colorFilterColor, new Color(0.72f, 0.82f, 1.00f), 0.40f);
        p.temperature = basePreset.temperature - 10f;
        // floodlightIntensity is also used as a concourse-emissive scale hint
        // by StadiumArchitectureService at world-finals quality level.
        p.floodlightIntensity = Mathf.Max(p.floodlightIntensity, 1.30f);
        p.transitionDuration = 2.00f;
        return p;
    }

    // ---------------------------------------------------------------------------
    // Floodlight helpers
    // ---------------------------------------------------------------------------

    public static bool ShouldShowFloodlights(LightingPreset preset, int stadiumTier)
    {
        if (preset.isNight || preset.isDusk)
        {
            return true;
        }

        // Higher-tier stadiums show decorative floodlights even in daylight
        return stadiumTier >= 4;
    }

    public static int GetFloodlightCount(int stadiumTier, LightingPreset preset)
    {
        var baseCount = stadiumTier switch
        {
            1 => 4,
            2 => 8,
            3 => 12,
            4 => 16,
            5 => 20,
            _ => 4,
        };

        if (!preset.isNight && !preset.isDusk && stadiumTier < 4)
        {
            // Daytime at lower tiers: no active floodlights
            return 0;
        }

        return baseCount;
    }

    // ---------------------------------------------------------------------------
    // Readability validators
    // ---------------------------------------------------------------------------

    public static bool IsTrackReadable(LightingPreset preset)
    {
        // Track is readable when ambient is sufficient and bloom is not extreme
        if (preset.bloomIntensity > 1.80f)
        {
            return false;
        }

        var effectiveLuminance = preset.ambientIntensity + preset.directionalIntensity * 0.5f;
        if (preset.isNight && preset.floodlightIntensity < 0.60f)
        {
            // Night without adequate floodlights risks lane line blow-out
            return false;
        }

        return effectiveLuminance >= 0.30f;
    }

    public static bool ValidateHUDReadability(LightingPreset preset)
    {
        // HUD dark panels need a minimum contrast delta against scene luminance
        var sceneBrightness = preset.ambientIntensity * 0.6f + preset.directionalIntensity * 0.4f;
        if (preset.isNight)
        {
            sceneBrightness += preset.floodlightIntensity * 0.5f;
        }

        // Bloom smearing reduces effective contrast
        var contrastPenalty = Mathf.Max(0f, preset.bloomIntensity - 0.80f) * 0.25f;
        var effectiveContrast = preset.contrast / 100f - contrastPenalty;

        // HUD is readable if scene isn't so bright it bleeds into dark panels
        return sceneBrightness < 2.20f && effectiveContrast > -0.30f;
    }

    // ---------------------------------------------------------------------------
    // Calibrated base presets
    // ---------------------------------------------------------------------------

    private static LightingPreset ClearDay()
    {
        return new LightingPreset
        {
            weatherId = "clear",
            displayName = "Clear Day",
            skyColor = new Color(0.42f, 0.68f, 0.95f),
            horizonColor = new Color(0.72f, 0.82f, 0.92f),
            groundColor = new Color(0.28f, 0.30f, 0.22f),
            ambientIntensity = 1.00f,
            directionalLightColor = new Color(1.00f, 0.97f, 0.90f),
            directionalIntensity = 1.20f,
            directionalRotation = new Vector3(52f, -30f, 0f),
            fogColor = new Color(0.66f, 0.79f, 0.93f),
            fogDensity = 0.0012f,   // stadium bowl is ~200 m across — keep it crisp
            bloomIntensity = 0.38f,
            vignetteIntensity = 0.08f,
            vignetteRadius = 0.72f,
            colorFilterColor = Color.white,
            saturation = 6f,
            contrast = 8f,
            temperature = 0f,
            isNight = false,
            isDusk = false,
            enableRainParticles = false,
            enableColdBreath = false,
            enableHeatHaze = false,
            enableWetSheen = false,
            rainIntensityScale = 0f,
            heatHazeScale = 0f,
            shadowSoftness = 0.65f,
            shadowDistance = 150f,
            floodlightIntensity = 0f,
            transitionDuration = 1.5f,
        };
    }

    private static LightingPreset ClearDusk()
    {
        return new LightingPreset
        {
            weatherId = "clear",
            displayName = "Clear Dusk",
            skyColor = new Color(0.28f, 0.22f, 0.38f),
            horizonColor = new Color(0.85f, 0.45f, 0.18f),
            groundColor = new Color(0.15f, 0.12f, 0.10f),
            ambientIntensity = 0.62f,
            directionalLightColor = new Color(1.00f, 0.68f, 0.40f),
            directionalIntensity = 0.55f,
            directionalRotation = new Vector3(8f, -60f, 0f),
            fogColor = new Color(0.52f, 0.35f, 0.28f),
            fogDensity = 0.008f,
            bloomIntensity = 0.55f,
            vignetteIntensity = 0.14f,
            vignetteRadius = 0.65f,
            colorFilterColor = new Color(1.00f, 0.92f, 0.82f),
            saturation = -2f,
            contrast = 5f,
            temperature = 12f,
            isNight = false,
            isDusk = true,
            enableRainParticles = false,
            enableColdBreath = false,
            enableHeatHaze = false,
            enableWetSheen = false,
            rainIntensityScale = 0f,
            heatHazeScale = 0f,
            shadowSoftness = 0.80f,
            shadowDistance = 100f,
            floodlightIntensity = 0.60f,
            transitionDuration = 1.5f,
        };
    }

    private static LightingPreset ClearNight()
    {
        return new LightingPreset
        {
            weatherId = "clear",
            displayName = "Clear Night",
            skyColor = new Color(0.04f, 0.04f, 0.12f),
            horizonColor = new Color(0.08f, 0.06f, 0.18f),
            groundColor = new Color(0.06f, 0.06f, 0.08f),
            ambientIntensity = 0.28f,
            directionalLightColor = new Color(0.60f, 0.65f, 0.85f),
            directionalIntensity = 0.08f,
            directionalRotation = new Vector3(-15f, 180f, 0f),
            fogColor = new Color(0.06f, 0.06f, 0.14f),
            fogDensity = 0.012f,
            bloomIntensity = 0.65f,
            vignetteIntensity = 0.22f,
            vignetteRadius = 0.60f,
            colorFilterColor = new Color(0.88f, 0.90f, 1.00f),
            saturation = -8f,
            contrast = 14f,
            temperature = -12f,
            isNight = true,
            isDusk = false,
            enableRainParticles = false,
            enableColdBreath = false,
            enableHeatHaze = false,
            enableWetSheen = false,
            rainIntensityScale = 0f,
            heatHazeScale = 0f,
            shadowSoftness = 0.90f,
            shadowDistance = 80f,
            floodlightIntensity = 1.20f,
            transitionDuration = 2.0f,
        };
    }

    private static LightingPreset RainDay()
    {
        return new LightingPreset
        {
            weatherId = "rain",
            displayName = "Rain Day",
            skyColor = new Color(0.30f, 0.32f, 0.34f),
            horizonColor = new Color(0.40f, 0.42f, 0.44f),
            groundColor = new Color(0.18f, 0.18f, 0.18f),
            ambientIntensity = 0.72f,
            directionalLightColor = new Color(0.78f, 0.80f, 0.85f),
            directionalIntensity = 0.55f,
            directionalRotation = new Vector3(65f, -20f, 0f),
            fogColor = new Color(0.50f, 0.52f, 0.55f),
            fogDensity = 0.022f,
            bloomIntensity = 0.28f,
            vignetteIntensity = 0.15f,
            vignetteRadius = 0.68f,
            colorFilterColor = new Color(0.90f, 0.92f, 0.96f),
            saturation = -18f,
            contrast = -6f,
            temperature = -8f,
            isNight = false,
            isDusk = false,
            enableRainParticles = true,
            enableColdBreath = false,
            enableHeatHaze = false,
            enableWetSheen = true,
            rainIntensityScale = 0.80f,
            heatHazeScale = 0f,
            shadowSoftness = 0.95f,
            shadowDistance = 80f,
            floodlightIntensity = 0f,
            transitionDuration = 2.0f,
        };
    }

    private static LightingPreset RainNight()
    {
        return new LightingPreset
        {
            weatherId = "rain",
            displayName = "Rain Night",
            skyColor = new Color(0.04f, 0.04f, 0.08f),
            horizonColor = new Color(0.08f, 0.08f, 0.12f),
            groundColor = new Color(0.05f, 0.05f, 0.07f),
            ambientIntensity = 0.22f,
            directionalLightColor = new Color(0.50f, 0.55f, 0.65f),
            directionalIntensity = 0.06f,
            directionalRotation = new Vector3(-10f, 180f, 0f),
            fogColor = new Color(0.08f, 0.09f, 0.12f),
            fogDensity = 0.028f,
            bloomIntensity = 0.75f,
            vignetteIntensity = 0.28f,
            vignetteRadius = 0.58f,
            colorFilterColor = new Color(0.80f, 0.85f, 0.95f),
            saturation = -22f,
            contrast = 10f,
            temperature = -15f,
            isNight = true,
            isDusk = false,
            enableRainParticles = true,
            enableColdBreath = false,
            enableHeatHaze = false,
            enableWetSheen = true,
            rainIntensityScale = 1.00f,
            heatHazeScale = 0f,
            shadowSoftness = 1.00f,
            shadowDistance = 60f,
            floodlightIntensity = 1.30f,
            transitionDuration = 2.5f,
        };
    }

    private static LightingPreset ColdDay()
    {
        return new LightingPreset
        {
            weatherId = "cold",
            displayName = "Cold Day",
            skyColor = new Color(0.68f, 0.78f, 0.88f),
            horizonColor = new Color(0.80f, 0.88f, 0.94f),
            groundColor = new Color(0.22f, 0.24f, 0.26f),
            ambientIntensity = 0.88f,
            directionalLightColor = new Color(0.88f, 0.90f, 1.00f),
            directionalIntensity = 0.95f,
            directionalRotation = new Vector3(38f, -25f, 0f),
            fogColor = new Color(0.75f, 0.82f, 0.90f),
            fogDensity = 0.010f,
            bloomIntensity = 0.32f,
            vignetteIntensity = 0.10f,
            vignetteRadius = 0.70f,
            colorFilterColor = new Color(0.92f, 0.95f, 1.00f),
            saturation = -5f,
            contrast = 4f,
            temperature = -20f,
            isNight = false,
            isDusk = false,
            enableRainParticles = false,
            enableColdBreath = true,
            enableHeatHaze = false,
            enableWetSheen = false,
            rainIntensityScale = 0f,
            heatHazeScale = 0f,
            shadowSoftness = 0.70f,
            shadowDistance = 130f,
            floodlightIntensity = 0f,
            transitionDuration = 1.8f,
        };
    }

    private static LightingPreset HotDay()
    {
        return new LightingPreset
        {
            weatherId = "hot",
            displayName = "Hot Day",
            skyColor = new Color(0.52f, 0.72f, 0.98f),
            horizonColor = new Color(0.85f, 0.90f, 0.95f),
            groundColor = new Color(0.35f, 0.32f, 0.18f),
            ambientIntensity = 1.20f,
            directionalLightColor = new Color(1.00f, 0.98f, 0.88f),
            directionalIntensity = 1.55f,
            directionalRotation = new Vector3(75f, -10f, 0f),
            fogColor = new Color(0.88f, 0.90f, 0.88f),
            fogDensity = 0.003f,
            bloomIntensity = 0.55f,
            vignetteIntensity = 0.06f,
            vignetteRadius = 0.78f,
            colorFilterColor = new Color(1.00f, 0.97f, 0.88f),
            saturation = 10f,
            contrast = 12f,
            temperature = 25f,
            isNight = false,
            isDusk = false,
            enableRainParticles = false,
            enableColdBreath = false,
            enableHeatHaze = true,
            enableWetSheen = false,
            rainIntensityScale = 0f,
            heatHazeScale = 0.65f,
            shadowSoftness = 0.50f,
            shadowDistance = 160f,
            floodlightIntensity = 0f,
            transitionDuration = 1.5f,
        };
    }

    private static LightingPreset OvercastDay()
    {
        return new LightingPreset
        {
            weatherId = "overcast",
            displayName = "Overcast Day",
            skyColor = new Color(0.48f, 0.50f, 0.52f),
            horizonColor = new Color(0.58f, 0.60f, 0.62f),
            groundColor = new Color(0.20f, 0.20f, 0.20f),
            ambientIntensity = 0.80f,
            directionalLightColor = new Color(0.85f, 0.86f, 0.88f),
            directionalIntensity = 0.60f,
            directionalRotation = new Vector3(60f, -15f, 0f),
            fogColor = new Color(0.60f, 0.62f, 0.64f),
            fogDensity = 0.014f,
            bloomIntensity = 0.22f,
            vignetteIntensity = 0.12f,
            vignetteRadius = 0.70f,
            colorFilterColor = new Color(0.94f, 0.95f, 0.96f),
            saturation = -10f,
            contrast = 2f,
            temperature = -5f,
            isNight = false,
            isDusk = false,
            enableRainParticles = false,
            enableColdBreath = false,
            enableHeatHaze = false,
            enableWetSheen = false,
            rainIntensityScale = 0f,
            heatHazeScale = 0f,
            shadowSoftness = 0.92f,
            shadowDistance = 100f,
            floodlightIntensity = 0f,
            transitionDuration = 1.5f,
        };
    }

    private static LightingPreset ClearGoldenHour()
    {
        return new LightingPreset
        {
            weatherId = "clear",
            displayName = "PRO Golden Hour",
            skyColor = new Color(0.35f, 0.22f, 0.42f),
            horizonColor = new Color(1.00f, 0.60f, 0.20f),
            groundColor = new Color(0.18f, 0.12f, 0.08f),
            ambientIntensity = 0.85f,
            directionalLightColor = new Color(1.00f, 0.78f, 0.35f),
            directionalIntensity = 1.30f,
            directionalRotation = new Vector3(12f, -50f, 0f),
            fogColor = new Color(0.65f, 0.40f, 0.25f),
            fogDensity = 0.006f,
            bloomIntensity = 1.10f,
            vignetteIntensity = 0.12f,
            vignetteRadius = 0.72f,
            colorFilterColor = new Color(1.00f, 0.94f, 0.88f),
            saturation = 18f,
            contrast = 15f,
            temperature = 22f,
            isNight = false,
            isDusk = true,
            enableRainParticles = false,
            enableColdBreath = false,
            enableHeatHaze = false,
            enableWetSheen = false,
            rainIntensityScale = 0f,
            heatHazeScale = 0f,
            shadowSoftness = 0.75f,
            shadowDistance = 150f,
            floodlightIntensity = 0.80f,
            transitionDuration = 1.5f,
        };
    }

}
