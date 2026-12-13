using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Predefined times of day for the Olympic Stadium.
/// </summary>
public enum StadiumTimeOfDay
{
    Sunrise = 0, // Východ slunce (warm morning gold, long low shadows)
    Noon = 1,    // Poledne (high sun, bright crisp white light)
    Sunset = 2,  // Západ slunce (golden hour, amber-magenta sky, dusk floodlights)
    Night = 3    // Noční mítink (deep indigo, high-intensity broadcast floodlights & volumetric shafts)
}

/// <summary>
/// Photometric and atmospheric parameters for stadium lighting.
/// </summary>
[Serializable]
public struct StadiumLightingProfile
{
    public StadiumTimeOfDay timeOfDay;
    public Color sunColor;
    public float sunIntensity;
    public Vector3 sunEulerAngles;
    public Color ambientSkyColor;
    public Color ambientEquatorColor;
    public Color ambientGroundColor;
    public Color fogColor;
    public float fogDensity;
    public bool floodlightsEnabled;
    public float floodlightIntensity;
    public Color floodlightColor;
    public float volumetricLightShaftAlpha;
}

/// <summary>
/// Dynamic Time-of-Day Stadium Lighting Manager for RunCyra.
/// Manages directional sunlight/moonlight, ambient sky tones, fog, and 4-tower broadcast floodlights
/// with volumetric light shafts. Provides seamless lerp transitions during race events.
/// </summary>
public sealed class StadiumLighting : MonoBehaviour
{
    public static StadiumLighting Instance { get; private set; }

    [Header("Current Lighting State")]
    [SerializeField] private StadiumTimeOfDay _currentTimeOfDay = StadiumTimeOfDay.Noon;
    [SerializeField] private float _transitionDuration = 3.0f;
    [SerializeField] private bool _volumetricsEnabled = true;

    public StadiumTimeOfDay CurrentTimeOfDay => _currentTimeOfDay;
    public bool IsTransitioning { get; private set; } = false;
    public float TransitionProgress01 { get; private set; } = 1.0f;
    public StadiumLightingProfile ActiveProfile { get; private set; }

    // ── Hierarchy References ───────────────────────────────────────────────────
    private Light _mainDirectionalLight;
    private readonly List<Light> _floodlights = new List<Light>();
    private readonly List<GameObject> _volumetricShafts = new List<GameObject>();
    private Coroutine _transitionRoutine;

    // ── Auto-Installation ──────────────────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("StadiumLighting");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<StadiumLighting>();
    }

    public static void EnsureInstalled()
    {
        if (Instance == null)
        {
            AutoInstall();
        }
    }

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(gameObject);
            return;
        }

        Instance = this;
        DontDestroyOnLoad(gameObject);
        FindOrCreateSceneLights();
        ActiveProfile = GetPresetProfile(_currentTimeOfDay);
        ApplyProfile(ActiveProfile);
    }

    private void Start()
    {
        if (AdaptiveQualityScaler.Instance != null)
        {
            AdaptiveQualityScaler.Instance.OnTierChanged += HandleQualityTierChanged;
            SetVolumetricEnabled(AdaptiveQualityScaler.Instance.CurrentTier != QualityTier.BatterySaver);
        }
    }

    private void HandleQualityTierChanged(QualityTier tier)
    {
        SetVolumetricEnabled(tier != QualityTier.BatterySaver);
    }

    private void OnDestroy()
    {
        if (AdaptiveQualityScaler.Instance != null)
        {
            AdaptiveQualityScaler.Instance.OnTierChanged -= HandleQualityTierChanged;
        }

        if (Instance == this)
        {
            Instance = null;
        }
    }

    // ── Pure Static Profile Presets & Interpolation ───────────────────────────

    /// <summary>
    /// Returns the photometric and atmospheric profile for the specified time of day.
    /// </summary>
    public static StadiumLightingProfile GetPresetProfile(StadiumTimeOfDay tod)
    {
        switch (tod)
        {
            case StadiumTimeOfDay.Sunrise:
                return new StadiumLightingProfile
                {
                    timeOfDay = StadiumTimeOfDay.Sunrise,
                    sunColor = new Color(1.00f, 0.72f, 0.46f),
                    sunIntensity = 1.20f,
                    sunEulerAngles = new Vector3(14.0f, 65.0f, 0.0f),
                    ambientSkyColor = new Color(0.48f, 0.52f, 0.68f),
                    ambientEquatorColor = new Color(0.62f, 0.48f, 0.36f),
                    ambientGroundColor = new Color(0.22f, 0.18f, 0.14f),
                    fogColor = new Color(0.85f, 0.65f, 0.50f),
                    fogDensity = 0.005f,
                    floodlightsEnabled = false,
                    floodlightIntensity = 0.0f,
                    floodlightColor = new Color(1.0f, 0.90f, 0.80f),
                    volumetricLightShaftAlpha = 0.08f
                };

            case StadiumTimeOfDay.Sunset:
                return new StadiumLightingProfile
                {
                    timeOfDay = StadiumTimeOfDay.Sunset,
                    sunColor = new Color(1.00f, 0.42f, 0.16f),
                    sunIntensity = 1.10f,
                    sunEulerAngles = new Vector3(8.0f, 262.0f, 0.0f),
                    ambientSkyColor = new Color(0.42f, 0.26f, 0.48f),
                    ambientEquatorColor = new Color(0.72f, 0.36f, 0.20f),
                    ambientGroundColor = new Color(0.18f, 0.12f, 0.10f),
                    fogColor = new Color(0.82f, 0.40f, 0.28f),
                    fogDensity = 0.008f,
                    floodlightsEnabled = true,
                    floodlightIntensity = 0.65f,
                    floodlightColor = new Color(1.00f, 0.85f, 0.65f),
                    volumetricLightShaftAlpha = 0.35f
                };

            case StadiumTimeOfDay.Night:
                return new StadiumLightingProfile
                {
                    timeOfDay = StadiumTimeOfDay.Night,
                    sunColor = new Color(0.20f, 0.28f, 0.48f), // Cool moonlight
                    sunIntensity = 0.30f,
                    sunEulerAngles = new Vector3(45.0f, 210.0f, 0.0f),
                    ambientSkyColor = new Color(0.06f, 0.09f, 0.18f),
                    ambientEquatorColor = new Color(0.10f, 0.14f, 0.24f),
                    ambientGroundColor = new Color(0.04f, 0.05f, 0.08f),
                    fogColor = new Color(0.05f, 0.08f, 0.18f),
                    fogDensity = 0.012f,
                    floodlightsEnabled = true,
                    floodlightIntensity = 2.80f,
                    floodlightColor = new Color(0.92f, 0.96f, 1.00f),
                    volumetricLightShaftAlpha = 0.85f
                };

            case StadiumTimeOfDay.Noon:
            default:
                return new StadiumLightingProfile
                {
                    timeOfDay = StadiumTimeOfDay.Noon,
                    sunColor = new Color(1.00f, 0.98f, 0.92f), // Crisp high sun
                    sunIntensity = 1.55f,
                    sunEulerAngles = new Vector3(68.0f, 175.0f, 0.0f),
                    ambientSkyColor = new Color(0.55f, 0.68f, 0.85f),
                    ambientEquatorColor = new Color(0.48f, 0.55f, 0.60f),
                    ambientGroundColor = new Color(0.25f, 0.25f, 0.22f),
                    fogColor = new Color(0.65f, 0.75f, 0.85f),
                    fogDensity = 0.002f,
                    floodlightsEnabled = false,
                    floodlightIntensity = 0.0f,
                    floodlightColor = Color.white,
                    volumetricLightShaftAlpha = 0.04f
                };
        }
    }

    /// <summary>
    /// Smoothly interpolates between two lighting profiles.
    /// </summary>
    public static StadiumLightingProfile LerpProfiles(StadiumLightingProfile a, StadiumLightingProfile b, float t)
    {
        t = Mathf.Clamp01(t);

        // Spherical rotation interpolation for realistic sun trajectory
        Quaternion rotA = Quaternion.Euler(a.sunEulerAngles);
        Quaternion rotB = Quaternion.Euler(b.sunEulerAngles);
        Vector3 blendedEuler = Quaternion.Slerp(rotA, rotB, t).eulerAngles;

        return new StadiumLightingProfile
        {
            timeOfDay = t >= 0.5f ? b.timeOfDay : a.timeOfDay,
            sunColor = Color.Lerp(a.sunColor, b.sunColor, t),
            sunIntensity = Mathf.Lerp(a.sunIntensity, b.sunIntensity, t),
            sunEulerAngles = blendedEuler,
            ambientSkyColor = Color.Lerp(a.ambientSkyColor, b.ambientSkyColor, t),
            ambientEquatorColor = Color.Lerp(a.ambientEquatorColor, b.ambientEquatorColor, t),
            ambientGroundColor = Color.Lerp(a.ambientGroundColor, b.ambientGroundColor, t),
            fogColor = Color.Lerp(a.fogColor, b.fogColor, t),
            fogDensity = Mathf.Lerp(a.fogDensity, b.fogDensity, t),
            floodlightsEnabled = (a.floodlightsEnabled && t < 0.5f) || (b.floodlightsEnabled && t >= 0.5f) || (a.floodlightsEnabled && b.floodlightsEnabled),
            floodlightIntensity = Mathf.Lerp(a.floodlightIntensity, b.floodlightIntensity, t),
            floodlightColor = Color.Lerp(a.floodlightColor, b.floodlightColor, t),
            volumetricLightShaftAlpha = Mathf.Lerp(a.volumetricLightShaftAlpha, b.volumetricLightShaftAlpha, t)
        };
    }

    // ── Runtime Transitions & Light Application ───────────────────────────────

    /// <summary>
    /// Starts a smooth lerp transition to a target time of day.
    /// </summary>
    public void TransitionTo(StadiumTimeOfDay targetTime, float durationSeconds = -1f)
    {
        if (durationSeconds < 0f) durationSeconds = _transitionDuration;

        if (_transitionRoutine != null)
        {
            StopCoroutine(_transitionRoutine);
        }

        StadiumLightingProfile startProfile = ActiveProfile;
        StadiumLightingProfile targetProfile = GetPresetProfile(targetTime);

        if (Application.isPlaying && durationSeconds > 0.05f)
        {
            _transitionRoutine = StartCoroutine(TransitionCoroutine(startProfile, targetProfile, durationSeconds, targetTime));
        }
        else
        {
            _currentTimeOfDay = targetTime;
            ActiveProfile = targetProfile;
            ApplyProfile(ActiveProfile);
        }
    }

    private IEnumerator TransitionCoroutine(StadiumLightingProfile start, StadiumLightingProfile target, float duration, StadiumTimeOfDay targetTime)
    {
        IsTransitioning = true;
        float elapsed = 0f;

        while (elapsed < duration)
        {
            elapsed += Time.deltaTime;
            float rawT = Mathf.Clamp01(elapsed / duration);
            float smoothT = Mathf.SmoothStep(0f, 1f, rawT);
            TransitionProgress01 = smoothT;

            ActiveProfile = LerpProfiles(start, target, smoothT);
            ApplyProfile(ActiveProfile);
            yield return null;
        }

        IsTransitioning = false;
        TransitionProgress01 = 1.0f;
        _currentTimeOfDay = targetTime;
        ActiveProfile = target;
        ApplyProfile(ActiveProfile);
        _transitionRoutine = null;
    }

    /// <summary>
    /// Applies a lighting profile to the active Unity scene RenderSettings and lights.
    /// </summary>
    public void ApplyProfile(StadiumLightingProfile profile)
    {
        // 1. Directional Sun/Moon Light
        if (_mainDirectionalLight != null)
        {
            _mainDirectionalLight.color = profile.sunColor;
            _mainDirectionalLight.intensity = profile.sunIntensity;
            _mainDirectionalLight.transform.rotation = Quaternion.Euler(profile.sunEulerAngles);
        }

        // 2. Ambient Environment
        RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Trilight;
        RenderSettings.ambientSkyColor = profile.ambientSkyColor;
        RenderSettings.ambientEquatorColor = profile.ambientEquatorColor;
        RenderSettings.ambientGroundColor = profile.ambientGroundColor;

        // 3. Fog
        RenderSettings.fog = true;
        RenderSettings.fogColor = profile.fogColor;
        RenderSettings.fogDensity = profile.fogDensity;

        // 4. Stadium Floodlights
        for (int i = 0; i < _floodlights.Count; i++)
        {
            var fl = _floodlights[i];
            if (fl != null)
            {
                fl.enabled = profile.floodlightsEnabled;
                fl.intensity = profile.floodlightIntensity;
                fl.color = profile.floodlightColor;
            }
        }

        // 5. Volumetric Light Shafts
        float effectiveShaftAlpha = _volumetricsEnabled ? profile.volumetricLightShaftAlpha : 0f;
        for (int i = 0; i < _volumetricShafts.Count; i++)
        {
            var shaft = _volumetricShafts[i];
            if (shaft != null)
            {
                shaft.SetActive(effectiveShaftAlpha > 0.01f);
                var renderer = shaft.GetComponent<Renderer>();
                if (renderer != null && renderer.material != null)
                {
                    Color c = profile.floodlightColor;
                    c.a = effectiveShaftAlpha * 0.45f;
                    if (renderer.material.HasProperty("_Color")) renderer.material.SetColor("_Color", c);
                    if (renderer.material.HasProperty("_BaseColor")) renderer.material.SetColor("_BaseColor", c);
                }
            }
        }
    }

    public void SetVolumetricEnabled(bool enabled)
    {
        _volumetricsEnabled = enabled;
        ApplyProfile(ActiveProfile);
    }

    // ── Procedural Scene Light Setup ──────────────────────────────────────────

    private void FindOrCreateSceneLights()
    {
        // Find existing directional light or create one
        var lights = FindObjectsByType<Light>();
        for (int i = 0; i < lights.Length; i++)
        {
            if (lights[i].type == LightType.Directional)
            {
                _mainDirectionalLight = lights[i];
                break;
            }
        }

        if (_mainDirectionalLight == null)
        {
            var lightGo = new GameObject("StadiumMainDirectionalLight");
            _mainDirectionalLight = lightGo.AddComponent<Light>();
            _mainDirectionalLight.type = LightType.Directional;
            _mainDirectionalLight.shadows = LightShadows.Soft;
            lightGo.transform.SetParent(transform, false);
        }

        // Build 4 stadium floodlight towers (NW, NE, SE, SW)
        Vector3[] towerPositions = new[]
        {
            new Vector3(-55f, 32f, -10f),
            new Vector3(55f, 32f, -10f),
            new Vector3(-55f, 32f, 110f),
            new Vector3(55f, 32f, 110f)
        };

        Vector3 trackCenter = new Vector3(0f, 0f, 50f);

        _floodlights.Clear();
        _volumetricShafts.Clear();

        for (int i = 0; i < towerPositions.Length; i++)
        {
            Vector3 pos = towerPositions[i];
            var towerGo = new GameObject($"StadiumFloodlightTower_{i}");
            towerGo.transform.SetParent(transform, false);
            towerGo.transform.position = pos;
            towerGo.transform.LookAt(trackCenter);

            var spot = towerGo.AddComponent<Light>();
            spot.type = LightType.Spot;
            spot.range = 140f;
            spot.spotAngle = 65f;
            spot.intensity = 2.5f;
            spot.shadows = LightShadows.None; // Save fillrate for 60 FPS
            _floodlights.Add(spot);

            // Volumetric conical light shaft (procedural cylinder tapering down)
            var shaft = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            shaft.name = "VolumetricLightShaft";
            shaft.transform.SetParent(towerGo.transform, false);
            shaft.transform.localPosition = new Vector3(0f, 0f, 35f);
            shaft.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
            shaft.transform.localScale = new Vector3(18f, 35f, 18f);

            var col = shaft.GetComponent<Collider>();
            if (col != null) Destroy(col);

            var r = shaft.GetComponent<Renderer>();
            if (r != null)
            {
                Shader s = Shader.Find("Universal Render Pipeline/Unlit");
                if (s == null) s = Shader.Find("Sprites/Default");
                var mat = new Material(s);
                mat.color = new Color(0.9f, 0.95f, 1.0f, 0.15f);
                r.sharedMaterial = mat;
            }

            _volumetricShafts.Add(shaft);
        }
    }
}
