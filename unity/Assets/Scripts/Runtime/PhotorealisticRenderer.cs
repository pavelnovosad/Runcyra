using System.Collections;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

/// <summary>
/// Photorealistic post-processing chain for RunCyra.
///
/// Attach to the main camera's parent or any persistent GameObject.
/// Creates a global Volume at priority 100 (above scene volumes) and
/// configures a full cinematic post-processing stack.
///
/// Quality tiers (driven by MobilePerformanceGovernor.qualityPreset):
///   0 = Low  — bloom + basic colour grading only
///   1 = Med  — + SSAO + film grain + vignette
///   2 = High — full stack including DoF + chromatic aberration
///
/// Call SetQuality(int) at runtime to reconfigure without recreation.
/// Call SetWetEnvironment(float t) to blend roughness/albedo wet factor.
/// Call SetTimeOfDay(float hour) to shift white balance + exposure.
/// </summary>
[DefaultExecutionOrder(-200)]
public sealed class PhotorealisticRenderer : MonoBehaviour
{
    // ── Singleton ──────────────────────────────────────────────────────────────
    public static PhotorealisticRenderer Instance { get; private set; }

    // ── Inspector knobs (all overrideable at runtime) ──────────────────────────
    [Header("Quality")]
    [Range(0, 2)] public int qualityPreset = 2;

    [Header("Bloom")]
    public float bloomThreshold  = 1.15f;
    public float bloomIntensity  = 0.45f;
    public float bloomScatter    = 0.68f;
    public float bloomTint_R     = 1.00f;
    public float bloomTint_G     = 0.96f;
    public float bloomTint_B     = 0.90f;   // warm bloom

    [Header("Colour Grading")]
    public float postExposure    = 0.05f;
    public float contrast        = 9f;
    public float saturation      = 14f;
    public float hueShift        = 0f;
    [Range(-100,100)] public float whiteBalanceTemp   = -4f;  // stadium cool
    [Range(-100,100)] public float whiteBalanceTint   =  2f;

    [Header("Vignette")]
    public float vignetteIntensity  = 0.30f;
    public float vignetteSmoothness = 0.42f;
    public bool  vignetteRounded    = true;

    [Header("Film Grain")]
    public float filmGrainIntensity = 0.07f;

    [Header("Chromatic Aberration")]
    public float chromaticIntensity = 0.06f;

    [Header("Depth of Field (High only)")]
    public float dofFocalLength      = 55f;    // mm
    public float dofAperture         = 5.6f;   // f-stop
    public float dofFocusDistance    = 8f;     // metres to athlete
    public float dofBladeCount       = 9;
    public float dofBladeCurvature  = 0.5f;

    // Note: In URP 17 (Unity 6), SSAO is configured as a URP Renderer Feature,
    // not a Volume component. These values are exposed for inspector reference only;
    // runtime SSAO strength is driven via ScreenSpaceAmbientOcclusionSettings
    // on the active URP Renderer asset (see UnityPerformanceBootstrap.cs).
    [Header("SSAO (Renderer Feature — not Volume)")]
    public float ssaoRadius          = 0.45f;
    public float ssaoIntensity       = 1.25f;

    [Header("Shadows")]
    public float shadowsMidpointL    = 0.0f;
    public float shadowsMidpointR    = -0.01f;
    public float shadowsMidpointB    = -0.015f;
    public float midtoneSaturation   = 0.05f;
    public float highlightR          = 0.01f;
    public float highlightG          = 0.0f;
    public float highlightB          = -0.02f;

    // Global Shader Uniform IDs for PBR Shaders
    public static readonly int MainLightLuxID = Shader.PropertyToID("_MainLightLux");
    public static readonly int AmbientLuxID = Shader.PropertyToID("_AmbientLux");
    public static readonly int TimeOfDayAlphaID = Shader.PropertyToID("_TimeOfDayAlpha");

    public static void SetGlobalLightingUniforms(float mainLightLux, float ambientLux, float todAlpha)
    {
        Shader.SetGlobalFloat(MainLightLuxID, mainLightLux);
        Shader.SetGlobalFloat(AmbientLuxID, ambientLux);
        Shader.SetGlobalFloat(TimeOfDayAlphaID, todAlpha);
    }

    // ── Private URP overrides ──────────────────────────────────────────────────
    private Volume              _volume;
    private VolumeProfile       _profile;

    private Tonemapping         _tonemap;
    private Bloom               _bloom;
    private ColorAdjustments    _colorAdj;
    private WhiteBalance        _wbAdj;
    private Vignette            _vignette;
    private FilmGrain           _grain;
    private ChromaticAberration _ca;
    private DepthOfField        _dof;
    // SSAO: Renderer Feature in URP 17, configured via UnityPerformanceBootstrap
    private ShadowsMidtonesHighlights   _smh;
    private LiftGammaGain               _lgg;

    private bool _ready;

    // ── Lifecycle ──────────────────────────────────────────────────────────────
    private void Awake()
    {
        if (Instance != null && Instance != this) { Destroy(gameObject); return; }
        Instance = this;
        DontDestroyOnLoad(gameObject);
        _Build();
    }

    private void OnDestroy()
    {
        if (Instance == this) Instance = null;
        if (_profile != null) Destroy(_profile);
    }

    // ── Public API ─────────────────────────────────────────────────────────────
    public void SetQuality(int preset)
    {
        qualityPreset = Mathf.Clamp(preset, 0, 2);
        if (_ready) _Apply();
    }

    /// <param name="t">0 = dry, 1 = soaked</param>
    public void SetWetEnvironment(float t)
    {
        if (!_ready) return;
        // Reduce saturation in rain (grey desaturated look) + boost bloom slightly
        _colorAdj.saturation.Override(Mathf.Lerp(saturation, saturation * 0.65f, t));
        _bloom.intensity.Override(Mathf.Lerp(bloomIntensity, bloomIntensity * 1.4f, t));
        // Shift white balance cooler in rain
        _wbAdj.temperature.Override(Mathf.Lerp(whiteBalanceTemp, whiteBalanceTemp - 8f, t));
    }

    /// <param name="hour">Hour of day 0-24</param>
    public void SetTimeOfDay(float hour)
    {
        if (!_ready) return;
        // Golden hour: 6-8, 17-19 → warm tones, raised exposure
        float golden = Mathf.Max(
            1f - Mathf.Abs(hour - 7f)  / 1.5f,
            1f - Mathf.Abs(hour - 18f) / 1.5f);
        golden = Mathf.Clamp01(golden);

        // Night (22-5): deep blue, low exposure
        float night = 1f - Mathf.Clamp01((Mathf.Min(
            Mathf.Abs(hour - 0f), Mathf.Abs(hour - 24f)) < 3f ? 1f : 0f)
            + (hour > 21f || hour < 5f ? 1f : 0f));

        _wbAdj.temperature.Override(whiteBalanceTemp + golden * 22f - (1f - night) * 14f);
        _colorAdj.postExposure.Override(postExposure + golden * 0.25f - (1f - night) * 0.6f);
        _colorAdj.saturation.Override(saturation + golden * 8f - (1f - night) * 6f);

        // Calculate physical Lux levels and broadcast global shader uniforms
        float nightFactor = 1f - night; // 0 = daylight, 1 = night
        float mainLux = Mathf.Lerp(Mathf.Lerp(100_000f, 85_000f, golden), 2_500f, nightFactor);
        float ambientLux = Mathf.Lerp(Mathf.Lerp(25_000f, 18_000f, golden), 800f, nightFactor);
        float todAlpha = Mathf.Clamp01(nightFactor + golden * 0.5f);
        SetGlobalLightingUniforms(mainLux, ambientLux, todAlpha);
    }

    /// Drive depth-of-field focus distance when athlete is known.
    public void SetFocusDistance(float metres)
    {
        if (!_ready || qualityPreset < 2) return;
        _dof.focusDistance.Override(Mathf.Max(0.3f, metres));
    }

    /// Race intensity: blur, vignette, grain up during sprint.
    public void SetRaceIntensity(float t)
    {
        if (!_ready) return;
        _vignette.intensity.Override(vignetteIntensity + t * 0.18f);
        _grain.intensity.Override(filmGrainIntensity + t * 0.06f);
    }

    // ── Construction ───────────────────────────────────────────────────────────
    private void _Build()
    {
        var go = new GameObject("PhotorealisticRendererVolume");
        go.transform.SetParent(transform, false);
        DontDestroyOnLoad(go);

        _volume = go.AddComponent<Volume>();
        _volume.isGlobal = true;
        _volume.priority = 100f;
        _profile = ScriptableObject.CreateInstance<VolumeProfile>();
        _profile.name = "PhotorealisticRendererProfile";
        _volume.profile = _profile;

        // Always-on effects
        _tonemap  = _profile.Add<Tonemapping>();
        _bloom    = _profile.Add<Bloom>();
        _colorAdj = _profile.Add<ColorAdjustments>();
        _wbAdj    = _profile.Add<WhiteBalance>();
        _vignette = _profile.Add<Vignette>();
        _smh      = _profile.Add<ShadowsMidtonesHighlights>();
        _lgg      = _profile.Add<LiftGammaGain>();

        // Medium+ effects
        _grain = _profile.Add<FilmGrain>();

        // High-only effects
        _ca  = _profile.Add<ChromaticAberration>();
        _dof = _profile.Add<DepthOfField>();

        _ready = true;
        _Apply();
    }

    private void _Apply()
    {
        // ── Tonemapping ──────────────────────────────────────────────────────
        _tonemap.active = true;
        _tonemap.mode.Override(TonemappingMode.ACES);

        // ── Bloom ────────────────────────────────────────────────────────────
        _bloom.active = true;
        _bloom.threshold.Override(bloomThreshold);
        _bloom.intensity.Override(qualityPreset == 0 ? bloomIntensity * 0.5f : bloomIntensity);
        _bloom.scatter.Override(bloomScatter);
        _bloom.tint.Override(new Color(bloomTint_R, bloomTint_G, bloomTint_B, 1f));
        _bloom.highQualityFiltering.Override(qualityPreset >= 2);

        // ── Colour adjustments ───────────────────────────────────────────────
        _colorAdj.active = true;
        _colorAdj.postExposure.Override(postExposure);
        _colorAdj.contrast.Override(contrast);
        _colorAdj.saturation.Override(saturation);
        _colorAdj.hueShift.Override(hueShift);

        // ── White balance ────────────────────────────────────────────────────
        _wbAdj.active = true;
        _wbAdj.temperature.Override(whiteBalanceTemp);
        _wbAdj.tint.Override(whiteBalanceTint);

        // ── Shadows / midtones / highlights ──────────────────────────────────
        _smh.active = true;
        // Lift shadows very slightly toward blue-black
        _smh.shadows.Override(new Vector4(1f + shadowsMidpointL,
                                          1f + shadowsMidpointR,
                                          1f + shadowsMidpointB, 0f));
        // Tighten highlights toward warm white
        _smh.highlights.Override(new Vector4(1f + highlightR,
                                              1f + highlightG,
                                              1f + highlightB, 0f));

        // ── Lift / Gamma / Gain ───────────────────────────────────────────────
        _lgg.active = true;
        // Slight lift for shadow detail on mobile (avoids crushed blacks)
        _lgg.lift.Override(new Vector4(1f, 1f, 1f, 0.01f));
        _lgg.gain.Override(new Vector4(1f, 1f, 1f, 1.02f));

        // ── Vignette ─────────────────────────────────────────────────────────
        _vignette.active = true;
        _vignette.intensity.Override(vignetteIntensity);
        _vignette.smoothness.Override(vignetteSmoothness);
        _vignette.rounded.Override(vignetteRounded);

        // ── Film Grain ────────────────────────────────────────────────────────
        _grain.active = qualityPreset >= 1;
        _grain.type.Override(FilmGrainLookup.Thin2);
        _grain.intensity.Override(filmGrainIntensity);
        _grain.response.Override(0.8f);

        // SSAO is a Renderer Feature in URP 17 — configured via Renderer asset, not Volume.

        // ── Chromatic aberration ───────────────────────────────────────────────
        _ca.active = qualityPreset >= 2;
        _ca.intensity.Override(chromaticIntensity);

        // ── Depth of field (Bokeh, high only) ─────────────────────────────────
        _dof.active = qualityPreset >= 2;
        _dof.mode.Override(DepthOfFieldMode.Bokeh);
        _dof.focusDistance.Override(dofFocusDistance);
        _dof.focalLength.Override(dofFocalLength);
        _dof.aperture.Override(dofAperture);
        _dof.bladeCount.Override((int)dofBladeCount);
        _dof.bladeCurvature.Override(dofBladeCurvature);
        _dof.bladeRotation.Override(15f);

        // Broadcast initial global lighting uniforms for PBR shaders
        SetGlobalLightingUniforms(100_000f, 25_000f, 0.0f);
    }

}
