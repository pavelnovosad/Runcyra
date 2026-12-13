using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;

/// <summary>
/// Predefined dynamic weather types for RunCyra stadium events.
/// </summary>
public enum WeatherType
{
    Sunny = 0, // Slunečno / Jasno (warm crisp lighting, high visibility, calm wind)
    Rain = 1,  // Déšť / Mokrá dráha (rain particles, wet track reflections, spectators under roof)
    Fog = 2,   // Mlha / Opar (dense low-visibility mist, muted lighting, acoustic muffling)
    Wind = 3   // Vítr / Nárazový vítr (strong wind gusts, airborne dust, sprint time correction)
}

/// <summary>
/// Photometric, visual effects and acoustic parameters for a stadium weather condition.
/// </summary>
[Serializable]
public struct WeatherVFXProfile
{
    public WeatherType weatherType;
    public string displayName;
    public float particleCountMultiplier;  // 0.0 to 1.0 (scaled by AdaptiveQualityScaler)
    public float visibilityDistanceMeters;  // 45m (fog) to 800m (sunny)
    public float fogDensity;                // Exponential fog density
    public Color fogColor;                  // Atmospheric fog hue
    public float lightDimmingMultiplier;    // Sun & ambient light attenuation (1.0 = full sun, 0.5 = dark rain)
    public float windSpeedMps;              // Wind speed along stadium straight in m/s
    public float rainIntensity01;           // 0..1 rain volume and puddle wetness
    public float puddleReflectivity01;      // Puddle mirror specular reflectance
    public float acousticMuffleFactor01;    // 0..1 low-pass muffle on stadium crowd & starter gun
}

/// <summary>
/// Deterministic pre-race weather forecast generated from an integer seed.
/// Guarantees 100% reproducible race conditions for competitive leaderboards and esports.
/// </summary>
[Serializable]
public struct WeatherSeedForecast
{
    public int seed;
    public WeatherType weatherType;
    public WeatherVFXProfile profile;
    public float baseWindSpeedMps;
    public float windDirectionDeg;          // 0 = straight tailwind, 180 = headwind, 90/270 = crosswind
    public float temperatureCelsius;
    public float rainProbability01;
    public float windTimeCorrectionSeconds; // Athletics sprint time impact (TR17 standard)
}

/// <summary>
/// Dynamic Weather Manager for RunCyra Olympic Stadium.
/// Manages Sunny, Rain, Fog, and Wind conditions with dedicated VFX profiles,
/// smooth lerp transitions with Hermite fade, deterministic seed forecasting,
/// and direct integrations with StadiumLighting, AmbientAudio, CrowdManager, and AdaptiveQualityScaler.
/// </summary>
public sealed class WeatherManager : MonoBehaviour
{
    public static WeatherManager Instance { get; private set; }

    [Header("Current Weather State")]
    [SerializeField] private WeatherType _currentWeather = WeatherType.Sunny;
    [SerializeField] private float _transitionDuration = 3.5f;

    public WeatherType CurrentWeather => _currentWeather;
    public WeatherType TargetWeather { get; private set; } = WeatherType.Sunny;
    public WeatherVFXProfile ActiveProfile { get; private set; }
    public bool IsTransitioning { get; private set; } = false;
    public float TransitionProgress01 { get; private set; } = 1.0f;
    public int CurrentSeed { get; private set; } = 0;

    // ── Hierarchy & VFX Roots ──────────────────────────────────────────────────
    private ParticleSystem _rainParticleSystem;
    private ParticleSystem _fogMistParticleSystem;
    private ParticleSystem _windDustParticleSystem;
    private Coroutine _transitionRoutine;

    // ── Auto-Installation ──────────────────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("WeatherManager");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<WeatherManager>();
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
        ActiveProfile = GetPresetProfile(_currentWeather);
        SetupProceduralVFX();
        ApplyProfile(ActiveProfile);
    }

    private void Start()
    {
        if (AdaptiveQualityScaler.Instance != null)
        {
            AdaptiveQualityScaler.Instance.OnTierChanged += HandleQualityTierChanged;
            ApplyQualityTierParticleBudget(AdaptiveQualityScaler.Instance.CurrentTier);
        }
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

    private void HandleQualityTierChanged(QualityTier tier)
    {
        ApplyQualityTierParticleBudget(tier);
    }

    // ── Pure Static Profile Presets ────────────────────────────────────────────

    /// <summary>
    /// Returns the photometric and atmospheric VFX profile for the specified weather type.
    /// </summary>
    public static WeatherVFXProfile GetPresetProfile(WeatherType type)
    {
        switch (type)
        {
            case WeatherType.Rain:
                return new WeatherVFXProfile
                {
                    weatherType = WeatherType.Rain,
                    displayName = "Déšť",
                    particleCountMultiplier = 1.0f,
                    visibilityDistanceMeters = 180.0f,
                    fogDensity = 0.015f,
                    fogColor = new Color(0.42f, 0.46f, 0.52f),
                    lightDimmingMultiplier = 0.52f,
                    windSpeedMps = 2.2f,
                    rainIntensity01 = 1.0f,
                    puddleReflectivity01 = 0.85f,
                    acousticMuffleFactor01 = 0.25f
                };

            case WeatherType.Fog:
                return new WeatherVFXProfile
                {
                    weatherType = WeatherType.Fog,
                    displayName = "Mlha",
                    particleCountMultiplier = 0.25f,
                    visibilityDistanceMeters = 45.0f,
                    fogDensity = 0.045f,
                    fogColor = new Color(0.78f, 0.82f, 0.88f),
                    lightDimmingMultiplier = 0.62f,
                    windSpeedMps = 0.2f,
                    rainIntensity01 = 0.0f,
                    puddleReflectivity01 = 0.15f,
                    acousticMuffleFactor01 = 0.70f // Dense mist muffles sound significantly
                };

            case WeatherType.Wind:
                return new WeatherVFXProfile
                {
                    weatherType = WeatherType.Wind,
                    displayName = "Vítr",
                    particleCountMultiplier = 0.40f,
                    visibilityDistanceMeters = 520.0f,
                    fogDensity = 0.006f,
                    fogColor = new Color(0.60f, 0.62f, 0.65f),
                    lightDimmingMultiplier = 0.92f,
                    windSpeedMps = 5.2f,
                    rainIntensity01 = 0.0f,
                    puddleReflectivity01 = 0.0f,
                    acousticMuffleFactor01 = 0.10f
                };

            case WeatherType.Sunny:
            default:
                return new WeatherVFXProfile
                {
                    weatherType = WeatherType.Sunny,
                    displayName = "Slunečno",
                    particleCountMultiplier = 0.0f,
                    visibilityDistanceMeters = 800.0f,
                    fogDensity = 0.002f,
                    fogColor = new Color(0.65f, 0.75f, 0.85f),
                    lightDimmingMultiplier = 1.0f,
                    windSpeedMps = 0.5f,
                    rainIntensity01 = 0.0f,
                    puddleReflectivity01 = 0.0f,
                    acousticMuffleFactor01 = 0.0f
                };
        }
    }

    /// <summary>
    /// Smoothly interpolates between two weather VFX profiles.
    /// </summary>
    public static WeatherVFXProfile LerpWeatherProfiles(WeatherVFXProfile a, WeatherVFXProfile b, float t)
    {
        t = Mathf.Clamp01(t);

        return new WeatherVFXProfile
        {
            weatherType = t >= 0.5f ? b.weatherType : a.weatherType,
            displayName = t >= 0.5f ? b.displayName : a.displayName,
            particleCountMultiplier = Mathf.Lerp(a.particleCountMultiplier, b.particleCountMultiplier, t),
            visibilityDistanceMeters = Mathf.Lerp(a.visibilityDistanceMeters, b.visibilityDistanceMeters, t),
            fogDensity = Mathf.Lerp(a.fogDensity, b.fogDensity, t),
            fogColor = Color.Lerp(a.fogColor, b.fogColor, t),
            lightDimmingMultiplier = Mathf.Lerp(a.lightDimmingMultiplier, b.lightDimmingMultiplier, t),
            windSpeedMps = Mathf.Lerp(a.windSpeedMps, b.windSpeedMps, t),
            rainIntensity01 = Mathf.Lerp(a.rainIntensity01, b.rainIntensity01, t),
            puddleReflectivity01 = Mathf.Lerp(a.puddleReflectivity01, b.puddleReflectivity01, t),
            acousticMuffleFactor01 = Mathf.Lerp(a.acousticMuffleFactor01, b.acousticMuffleFactor01, t)
        };
    }

    /// <summary>
    /// Generates a 100% deterministic pre-race weather forecast and profile from an integer seed.
    /// Provides identical conditions for competitive and repeatable leaderboard races.
    /// </summary>
    public static WeatherSeedForecast GenerateForecastFromSeed(int seed, float sprintDistanceMeters = 100f)
    {
        System.Random rng = new System.Random(seed);

        // Deterministic distribution:
        // 0..49 Sunny (50%), 50..69 Wind (20%), 70..89 Rain (20%), 90..99 Fog (10%)
        int roll = rng.Next(0, 100);
        WeatherType type;
        if (roll < 50) type = WeatherType.Sunny;
        else if (roll < 70) type = WeatherType.Wind;
        else if (roll < 90) type = WeatherType.Rain;
        else type = WeatherType.Fog;

        var baseProfile = GetPresetProfile(type);

        // Deterministic perturbations
        float temp = 14f + (float)rng.NextDouble() * 16f; // 14..30 C
        float windDir = (float)rng.NextDouble() * 360f;
        float windSpeedJitter = ((float)rng.NextDouble() * 1.6f) - 0.8f;
        float actualWindSpeed = Mathf.Max(0.1f, baseProfile.windSpeedMps + windSpeedJitter);
        baseProfile.windSpeedMps = Mathf.Round(actualWindSpeed * 10f) / 10f;

        // Athletics wind correction for sprint (e.g. 100m straight):
        // Tail wind (+): time decreases ~ 0.055s per m/s
        // Head wind (-): time increases ~ 0.055s per m/s
        // Projected component along track straight (0 deg is tailwind, 180 deg is headwind)
        float alongTrackWind = actualWindSpeed * Mathf.Cos(windDir * Mathf.Deg2Rad);
        float windCorrection = -0.055f * alongTrackWind * (sprintDistanceMeters / 100f);

        float rainProb = type == WeatherType.Rain ? 0.95f : (type == WeatherType.Fog ? 0.35f : 0.05f);

        return new WeatherSeedForecast
        {
            seed = seed,
            weatherType = type,
            profile = baseProfile,
            baseWindSpeedMps = baseProfile.windSpeedMps,
            windDirectionDeg = Mathf.Round(windDir * 10f) / 10f,
            temperatureCelsius = Mathf.Round(temp * 10f) / 10f,
            rainProbability01 = rainProb,
            windTimeCorrectionSeconds = Mathf.Round(windCorrection * 1000f) / 1000f
        };
    }

    // ── Runtime Transitions & Profile Application ─────────────────────────────

    /// <summary>
    /// Configures weather deterministically from a race seed.
    /// </summary>
    public void SetSeed(int seed, float sprintDistance = 100f)
    {
        CurrentSeed = seed;
        var forecast = GenerateForecastFromSeed(seed, sprintDistance);
        _currentWeather = forecast.weatherType;
        TargetWeather = forecast.weatherType;
        ActiveProfile = forecast.profile;
        ApplyProfile(ActiveProfile);
    }

    /// <summary>
    /// Starts a smooth lerp transition to a target weather type.
    /// </summary>
    public void TransitionTo(WeatherType target, float durationSeconds = -1f)
    {
        if (durationSeconds < 0f) durationSeconds = _transitionDuration;

        if (_transitionRoutine != null)
        {
            StopCoroutine(_transitionRoutine);
        }

        TargetWeather = target;
        WeatherVFXProfile startProfile = ActiveProfile;
        WeatherVFXProfile targetProfile = GetPresetProfile(target);

        if (Application.isPlaying && durationSeconds > 0.05f)
        {
            _transitionRoutine = StartCoroutine(TransitionCoroutine(startProfile, targetProfile, durationSeconds, target));
        }
        else
        {
            _currentWeather = target;
            ActiveProfile = targetProfile;
            ApplyProfile(ActiveProfile);
        }
    }

    private IEnumerator TransitionCoroutine(WeatherVFXProfile start, WeatherVFXProfile target, float duration, WeatherType targetType)
    {
        IsTransitioning = true;
        float elapsed = 0f;

        while (elapsed < duration)
        {
            elapsed += Time.deltaTime;
            float rawT = Mathf.Clamp01(elapsed / duration);
            float smoothT = Mathf.SmoothStep(0f, 1f, rawT);
            TransitionProgress01 = smoothT;

            ActiveProfile = LerpWeatherProfiles(start, target, smoothT);
            ApplyProfile(ActiveProfile);
            yield return null;
        }

        IsTransitioning = false;
        TransitionProgress01 = 1.0f;
        _currentWeather = targetType;
        ActiveProfile = target;
        ApplyProfile(ActiveProfile);
        _transitionRoutine = null;
    }

    /// <summary>
    /// Applies active weather parameters to StadiumLighting, AmbientAudio, and CrowdManager.
    /// </summary>
    public void ApplyProfile(WeatherVFXProfile profile)
    {
        // 1. Fog & Scene Visibility
        RenderSettings.fog = true;
        RenderSettings.fogColor = profile.fogColor;
        RenderSettings.fogDensity = profile.fogDensity;

        // 2. Modulate Stadium Lighting if active
        if (StadiumLighting.Instance != null && !StadiumLighting.Instance.IsTransitioning)
        {
            var baseProfile = StadiumLighting.Instance.ActiveProfile;
            baseProfile.fogColor = profile.fogColor;
            baseProfile.fogDensity = profile.fogDensity;
            // Apply dimming factor onto sun & ambient
            baseProfile.sunIntensity *= profile.lightDimmingMultiplier;
            StadiumLighting.Instance.ApplyProfile(baseProfile);
        }

        // 3. Connect with AmbientAudio
        if (AmbientAudio.Instance != null)
        {
            AmbientAudio.Instance.SetWeatherAcoustics(profile.rainIntensity01, profile.acousticMuffleFactor01);
        }

        // 4. Connect with CrowdManager (Rain shelter under roof canopy)
        if (CrowdManager.Instance != null)
        {
            bool needsShelter = profile.rainIntensity01 > 0.35f;
            CrowdManager.Instance.SetRainShelter(needsShelter, 0.45f);
        }

        // 5. Update Particle Systems
        UpdateVFXParticles(profile);
    }

    // ── Procedural Particle Systems & Quality Scaling ──────────────────────────

    private void SetupProceduralVFX()
    {
        var rainGo = new GameObject("VFX_ProceduralRain");
        rainGo.transform.SetParent(transform, false);
        _rainParticleSystem = rainGo.AddComponent<ParticleSystem>();
        var rainMain = _rainParticleSystem.main;
        rainMain.playOnAwake = false;
        rainMain.loop = true;
        rainMain.maxParticles = 1200;
        rainMain.startSpeed = 22f;
        rainMain.startSize = 0.12f;
        rainGo.transform.localPosition = new Vector3(0f, 25f, 50f);

        var fogGo = new GameObject("VFX_ProceduralFogMist");
        fogGo.transform.SetParent(transform, false);
        _fogMistParticleSystem = fogGo.AddComponent<ParticleSystem>();
        var fogMain = _fogMistParticleSystem.main;
        fogMain.playOnAwake = false;
        fogMain.loop = true;
        fogMain.maxParticles = 250;
        fogMain.startSpeed = 1.5f;
        fogMain.startSize = 14f;
        fogGo.transform.localPosition = new Vector3(0f, 4f, 50f);

        var windGo = new GameObject("VFX_ProceduralWindDust");
        windGo.transform.SetParent(transform, false);
        _windDustParticleSystem = windGo.AddComponent<ParticleSystem>();
        var windMain = _windDustParticleSystem.main;
        windMain.playOnAwake = false;
        windMain.loop = true;
        windMain.maxParticles = 300;
        windMain.startSpeed = 9f;
        windMain.startSize = 0.4f;
        windGo.transform.localPosition = new Vector3(0f, 5f, 50f);
    }

    private void UpdateVFXParticles(WeatherVFXProfile profile)
    {
        float qualityScale = 1.0f;
        if (AdaptiveQualityScaler.Instance != null)
        {
            qualityScale = GetQualityScaleMultiplier(AdaptiveQualityScaler.Instance.CurrentTier);
        }

        // Rain
        if (_rainParticleSystem != null)
        {
            var emission = _rainParticleSystem.emission;
            float rate = profile.rainIntensity01 * 600f * qualityScale;
            emission.rateOverTime = rate;
            if (rate > 1f && !_rainParticleSystem.isPlaying && Application.isPlaying)
                _rainParticleSystem.Play();
            else if (rate <= 1f && _rainParticleSystem.isPlaying)
                _rainParticleSystem.Stop();
        }

        // Fog
        if (_fogMistParticleSystem != null)
        {
            var emission = _fogMistParticleSystem.emission;
            float rate = (profile.weatherType == WeatherType.Fog ? 60f : 0f) * qualityScale;
            emission.rateOverTime = rate;
            if (rate > 1f && !_fogMistParticleSystem.isPlaying && Application.isPlaying)
                _fogMistParticleSystem.Play();
            else if (rate <= 1f && _fogMistParticleSystem.isPlaying)
                _fogMistParticleSystem.Stop();
        }

        // Wind
        if (_windDustParticleSystem != null)
        {
            var emission = _windDustParticleSystem.emission;
            float rate = (profile.weatherType == WeatherType.Wind ? 90f : 0f) * qualityScale;
            emission.rateOverTime = rate;
            if (rate > 1f && !_windDustParticleSystem.isPlaying && Application.isPlaying)
                _windDustParticleSystem.Play();
            else if (rate <= 1f && _windDustParticleSystem.isPlaying)
                _windDustParticleSystem.Stop();
        }
    }

    private static float GetQualityScaleMultiplier(QualityTier tier)
    {
        switch (tier)
        {
            case QualityTier.BatterySaver: return 0.35f; // Protect mobile fillrate and keep 60 FPS
            case QualityTier.Balanced: return 0.70f;
            case QualityTier.Ultra:
            default: return 1.00f;
        }
    }

    private void ApplyQualityTierParticleBudget(QualityTier tier)
    {
        UpdateVFXParticles(ActiveProfile);
    }
}
