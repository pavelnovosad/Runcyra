using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;
using RunCyra.VFX;

/// <summary>
/// Core weather condition states for stadium race events.
/// </summary>
public enum WeatherCondition
{
    Sunny = 0,      // Slunečno / Jasno
    Overcast = 1,   // Zataženo / Oblačno
    Rain = 2,       // Déšť / Mokrá dráha
    Windy = 3       // Větrno / Silný vítr
}

/// <summary>
/// Pre-race forecast containing expected weather, wind reading, temperature, and track traction.
/// </summary>
[Serializable]
public struct WeatherForecast
{
    public WeatherCondition condition;
    public float temperatureCelsius;
    public float windMetersPerSecond;       // + = tailwind, - = headwind
    public float crosswindAngleDegrees;     // 0 = straight, 90 = full lateral crosswind
    public float precipitationProbability;  // 0..1
    public float rainIntensity;             // 0..1
    public float trackTraction;             // 0..1
    public string headline;
    public string localizedName;
    public string badgeText;
}

/// <summary>
/// Dynamic Weather & Race Conditions Controller for RunCyra Stadium.
/// 
/// Manages:
/// 1. Pre-race forecast generation (Sunny, Overcast, Rain, Windy) with UI badges.
/// 2. Smooth runtime weather state machine during the race with blended transitions.
/// 3. Physics integration: reduced track traction in rain and puddle effects in URP.
/// 4. Wind physics: headwind / tailwind / crosswind speed correction with World Athletics rule validation.
/// 5. Integration with AdaptiveQualityScaler (rain automatically steps down particle tier for mobile GPU fillrate).
/// </summary>
public sealed class WeatherController : MonoBehaviour
{
    public static WeatherController Instance { get; private set; }

    // ── Constants ──────────────────────────────────────────────────────────────
    public const float DryTrackBaseTraction = 1.0f;
    public const float WetTrackMinTraction = 0.76f;         // 24% traction reduction in heavy rain
    public const float MaxLegalWindMps = 2.0f;              // World Athletics Rule TR17 record limit
    public const float BaseSprintDistanceMeters = 100.0f;

    // ── Current State ──────────────────────────────────────────────────────────
    public WeatherCondition CurrentCondition { get; private set; } = WeatherCondition.Sunny;
    public WeatherCondition TargetCondition { get; private set; } = WeatherCondition.Sunny;
    public bool IsTransitioning { get; private set; } = false;
    public float TransitionProgress { get; private set; } = 1.0f;   // 0..1
    public float TransitionDuration { get; private set; } = 5.0f;

    // ── Blended Runtime Parameters ─────────────────────────────────────────────
    public float CurrentRainIntensity { get; private set; } = 0.0f;     // 0..1
    public float CurrentWindSpeedMps { get; private set; } = 0.0f;      // + = tailwind, - = headwind
    public float CurrentCrosswindAngle { get; private set; } = 0.0f;    // 0..90 deg
    public float CurrentTraction { get; private set; } = 1.0f;          // 0..1
    public float CurrentPuddleDepth { get; private set; } = 0.0f;       // 0..1
    public float CurrentTemperatureCelsius { get; private set; } = 22.0f;

    // ── Transition Interpolation Buffers ───────────────────────────────────────
    private float _startRainIntensity = 0f;
    private float _targetRainIntensity = 0f;
    private float _startWindMps = 0f;
    private float _targetWindMps = 0f;
    private float _startCrosswind = 0f;
    private float _targetCrosswind = 0f;
    private float _startTraction = 1f;
    private float _targetTraction = 1f;
    private float _startTempC = 22f;
    private float _targetTempC = 22f;

    // ── Forecast & UI ──────────────────────────────────────────────────────────
    public WeatherForecast CurrentForecast { get; private set; }
    public string CurrentConditionLabel => FormatWeatherLabel(CurrentCondition);

    public event Action<WeatherCondition> OnWeatherChanged;
    public event Action<float> OnWeatherTransitionStep;

    // ── Visual Elements ────────────────────────────────────────────────────────
    private Transform _weatherVisualsRoot;
    private ParticleSystem _rainParticleSystem;
    private readonly List<GameObject> _puddleSurfaces = new List<GameObject>();

    // ── Lifecycle & Initialization ─────────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("WeatherController");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<WeatherController>();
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
        SetConditionImmediate(WeatherCondition.Sunny, 0.4f, 22.0f);
    }

    private void Update()
    {
        StepWeather(Time.deltaTime);
    }

    // ── Weather State Machine ──────────────────────────────────────────────────
    /// <summary>
    /// Immediately sets the weather condition without transition delay.
    /// </summary>
    public void SetConditionImmediate(WeatherCondition condition, float windMps = 0f, float tempC = 22f, float crosswindDeg = 0f)
    {
        CurrentCondition = condition;
        TargetCondition = condition;
        IsTransitioning = false;
        TransitionProgress = 1.0f;

        CurrentRainIntensity = GetConditionTargetRainIntensity(condition);
        CurrentWindSpeedMps = windMps;
        CurrentCrosswindAngle = crosswindDeg;
        CurrentTraction = CalculateTractionFactor(condition, CurrentRainIntensity);
        CurrentPuddleDepth = condition == WeatherCondition.Rain ? 1.0f : 0.0f;
        CurrentTemperatureCelsius = tempC;

        _startRainIntensity = _targetRainIntensity = CurrentRainIntensity;
        _startWindMps = _targetWindMps = CurrentWindSpeedMps;
        _startCrosswind = _targetCrosswind = CurrentCrosswindAngle;
        _startTraction = _targetTraction = CurrentTraction;
        _startTempC = _targetTempC = CurrentTemperatureCelsius;

        SyncAdaptiveQualityRainState();
        UpdateVisuals();
        OnWeatherChanged?.Invoke(CurrentCondition);
    }

    /// <summary>
    /// Initiates a smooth transition to a target weather condition.
    /// </summary>
    public void TransitionTo(WeatherCondition targetCondition, float duration = 5.0f, float targetWindMps = 0f, float targetCrosswindDeg = 0f)
    {
        if (duration <= 0.01f)
        {
            SetConditionImmediate(targetCondition, targetWindMps, CurrentTemperatureCelsius, targetCrosswindDeg);
            return;
        }

        TargetCondition = targetCondition;
        TransitionDuration = Mathf.Max(0.1f, duration);
        TransitionProgress = 0.0f;
        IsTransitioning = true;

        _startRainIntensity = CurrentRainIntensity;
        _targetRainIntensity = GetConditionTargetRainIntensity(targetCondition);

        _startWindMps = CurrentWindSpeedMps;
        _targetWindMps = targetWindMps;

        _startCrosswind = CurrentCrosswindAngle;
        _targetCrosswind = targetCrosswindDeg;

        _startTraction = CurrentTraction;
        _targetTraction = CalculateTractionFactor(targetCondition, _targetRainIntensity);

        _startTempC = CurrentTemperatureCelsius;
        _targetTempC = targetCondition switch
        {
            WeatherCondition.Sunny => 25.0f,
            WeatherCondition.Overcast => 19.0f,
            WeatherCondition.Rain => 16.0f,
            WeatherCondition.Windy => 18.0f,
            _ => 20.0f
        };
    }

    /// <summary>
    /// Steps the weather state machine forward by dt seconds.
    /// Fully deterministic and callable from unit tests.
    /// </summary>
    public void StepWeather(float dt)
    {
        if (IsTransitioning)
        {
            TransitionProgress = Mathf.Clamp01(TransitionProgress + dt / TransitionDuration);
            float smoothT = Mathf.SmoothStep(0f, 1f, TransitionProgress);

            CurrentRainIntensity = Mathf.Lerp(_startRainIntensity, _targetRainIntensity, smoothT);
            CurrentWindSpeedMps = Mathf.Lerp(_startWindMps, _targetWindMps, smoothT);
            CurrentCrosswindAngle = Mathf.Lerp(_startCrosswind, _targetCrosswind, smoothT);
            CurrentTraction = Mathf.Lerp(_startTraction, _targetTraction, smoothT);
            CurrentTemperatureCelsius = Mathf.Lerp(_startTempC, _targetTempC, smoothT);
            CurrentPuddleDepth = Mathf.Clamp01(CurrentRainIntensity * 1.25f);

            OnWeatherTransitionStep?.Invoke(TransitionProgress);

            if (TransitionProgress >= 1.0f)
            {
                CurrentCondition = TargetCondition;
                IsTransitioning = false;
                OnWeatherChanged?.Invoke(CurrentCondition);
            }

            SyncAdaptiveQualityRainState();
            UpdateVisuals();
        }
    }

    /// <summary>
    /// Test helper to simulate an entire transition deterministically in discrete steps.
    /// </summary>
    public void SimulateTransition(WeatherCondition from, WeatherCondition to, float duration, float stepDt)
    {
        SetConditionImmediate(from);
        TransitionTo(to, duration);
        int steps = Mathf.CeilToInt(duration / Mathf.Max(0.001f, stepDt)) + 1;
        for (int i = 0; i < steps; i++)
        {
            StepWeather(stepDt);
        }
    }

    private static float GetConditionTargetRainIntensity(WeatherCondition condition)
    {
        return condition switch
        {
            WeatherCondition.Rain => 1.0f,
            WeatherCondition.Overcast => 0.15f,
            _ => 0.0f
        };
    }

    private void SyncAdaptiveQualityRainState()
    {
        bool isRaining = CurrentRainIntensity > 0.10f;
        if (AdaptiveQualityScaler.Instance != null)
        {
            AdaptiveQualityScaler.Instance.IsRainingActive = isRaining;
        }
    }

    // ── Traction & Track Physics ───────────────────────────────────────────────
    /// <summary>
    /// Calculates the track surface traction coefficient (0..1) based on weather condition and rain intensity.
    /// Dry track = 1.00 (100% grip), Wet track in heavy rain = 0.76 (76% grip).
    /// </summary>
    public static float CalculateTractionFactor(WeatherCondition condition, float rainIntensity = 1.0f)
    {
        return condition switch
        {
            WeatherCondition.Sunny => DryTrackBaseTraction,
            WeatherCondition.Overcast => 0.98f,
            WeatherCondition.Windy => 0.95f,
            WeatherCondition.Rain => Mathf.Lerp(DryTrackBaseTraction, WetTrackMinTraction, Mathf.Clamp01(rainIntensity)),
            _ => DryTrackBaseTraction
        };
    }

    /// <summary>
    /// Computes the estimated sprint finish time penalty resulting from reduced track traction (slip / loss of horizontal impulse).
    /// </summary>
    public static float CalculateTractionTimePenalty(float tractionFactor, float baseTimeSeconds = 10.0f)
    {
        float tractionLoss = Mathf.Max(0f, 1.0f - tractionFactor);
        // On a 10s 100m, 24% traction reduction translates to ~0.288s time penalty
        return baseTimeSeconds * tractionLoss * 0.12f;
    }

    // ── Wind Physics & World Athletics Rules ───────────────────────────────────
    /// <summary>
    /// Returns true if tailwind does not exceed the World Athletics legal limit (+2.0 m/s) for record validation.
    /// </summary>
    public static bool IsWindLegal(float windMps)
    {
        return Mathf.Round(windMps * 10f) / 10f <= MaxLegalWindMps;
    }

    /// <summary>
    /// Calculates the sprint time correction delta based on wind speed and direction (longitudinal & lateral components).
    /// Negative delta = faster time (tailwind assistance).
    /// Positive delta = slower time (headwind resistance / crosswind instability).
    /// </summary>
    public static float CalculateWindTimeDelta(float windMps, float distanceMeters = 100.0f, float crosswindAngleDeg = 0.0f)
    {
        float distanceScale = distanceMeters / BaseSprintDistanceMeters;

        // Resolve longitudinal (tailwind / headwind) and lateral (crosswind) components
        float rad = crosswindAngleDeg * Mathf.Deg2Rad;
        float longitudinalWind = windMps * Mathf.Cos(rad);
        float lateralWind = Mathf.Abs(windMps * Mathf.Sin(rad));

        // Longitudinal wind correction based on standard athletics aerodynamics (Mureika / Ward-Smith):
        // Approx -0.055s per m/s of tailwind on 100m sprint.
        float longitudinalDelta = -0.055f * longitudinalWind * distanceScale;

        // Crosswind introduces lateral balance correction & increased stride instability:
        float crosswindPenalty = lateralWind * 0.015f * distanceScale;

        return longitudinalDelta + crosswindPenalty;
    }

    /// <summary>
    /// Formats wind speed into standard World Athletics format (e.g. "-1.2 m/s", "+1.4 m/s").
    /// </summary>
    public static string FormatWindReading(float windMps)
    {
        float rounded = Mathf.Round(windMps * 10f) / 10f;
        string sign = rounded > 0.001f ? "+" : "";
        return $"{sign}{rounded:F1} m/s";
    }

    /// <summary>
    /// Formats wind reading with athletics classification tag (e.g. "+1.4 m/s [LEGAL]", "+2.5 m/s [WIND-AIDED]", "-1.2 m/s [HEADWIND]").
    /// </summary>
    public static string FormatWindReadingWithStatus(float windMps)
    {
        float rounded = Mathf.Round(windMps * 10f) / 10f;
        string sign = rounded > 0.001f ? "+" : "";
        string status = rounded > MaxLegalWindMps ? "WIND-AIDED" : (rounded < -0.001f ? "HEADWIND" : "LEGAL");
        return $"{sign}{rounded:F1} m/s [{status}]";
    }

    // ── Pre-Race Forecast Generation ───────────────────────────────────────────
    /// <summary>
    /// Generates pre-race weather forecast for the upcoming meet.
    /// </summary>
    public WeatherForecast GeneratePreRaceForecast(string meetId = null, int seed = 0)
    {
        int hash = string.IsNullOrEmpty(meetId) ? seed : (meetId.GetHashCode() ^ seed);
        var prng = new System.Random(hash != 0 ? Mathf.Abs(hash) : 101);

        WeatherCondition cond = (WeatherCondition)(prng.Next(0, 4));
        float windMps = (float)(prng.NextDouble() * 5.0 - 2.5); // -2.5 to +2.5 m/s
        windMps = Mathf.Round(windMps * 10f) / 10f;
        float crosswind = prng.Next(0, 100) < 30 ? (float)(prng.NextDouble() * 45.0) : 0f;

        float tempC = cond switch
        {
            WeatherCondition.Sunny => (float)(22.0 + prng.NextDouble() * 6.0),
            WeatherCondition.Overcast => (float)(17.0 + prng.NextDouble() * 4.0),
            WeatherCondition.Rain => (float)(14.0 + prng.NextDouble() * 5.0),
            WeatherCondition.Windy => (float)(16.0 + prng.NextDouble() * 5.0),
            _ => 21.0f
        };

        float rainProb = cond == WeatherCondition.Rain ? 0.95f : (cond == WeatherCondition.Overcast ? 0.40f : 0.05f);
        float rainInt = cond == WeatherCondition.Rain ? 1.0f : 0.0f;
        float traction = CalculateTractionFactor(cond, rainInt);

        string condName = FormatWeatherLabel(cond);
        string headline = cond switch
        {
            WeatherCondition.Sunny => "Slunečno a suchá rychlá dráha",
            WeatherCondition.Overcast => "Zataženo s mírným vánkem",
            WeatherCondition.Rain => "Déšť a snížená trakce na trati",
            WeatherCondition.Windy => "Silný nárazový vítr v cílové rovince",
            _ => "Standardní podmínky"
        };

        string badge = FormatPreRaceBadge(cond, tempC, windMps, traction);

        CurrentForecast = new WeatherForecast
        {
            condition = cond,
            temperatureCelsius = tempC,
            windMetersPerSecond = windMps,
            crosswindAngleDegrees = crosswind,
            precipitationProbability = rainProb,
            rainIntensity = rainInt,
            trackTraction = traction,
            headline = headline,
            localizedName = condName,
            badgeText = badge
        };

        return CurrentForecast;
    }

    // ── UI Badges & HUD ────────────────────────────────────────────────────────
    /// <summary>
    /// Formats the pre-race weather badge text.
    /// </summary>
    public static string FormatPreRaceBadge(WeatherCondition cond, float tempC, float windMps, float traction)
    {
        string icon = GetWeatherIcon(cond);
        string name = FormatWeatherLabel(cond).ToUpperInvariant();
        int gripPercent = Mathf.RoundToInt(traction * 100f);
        return $"[{icon} {name} · {tempC:F0}°C · VÍTR {FormatWindReading(windMps)} · TRAKCE {gripPercent}%]";
    }

    /// <summary>
    /// Gets the pre-race badge text for the current forecast.
    /// </summary>
    public string GetPreRaceBadgeText()
    {
        if (string.IsNullOrEmpty(CurrentForecast.badgeText))
        {
            GeneratePreRaceForecast("current", 42);
        }
        return CurrentForecast.badgeText;
    }

    /// <summary>
    /// Formats live in-race HUD telemetry string.
    /// </summary>
    public string GetRaceHudText()
    {
        string icon = GetWeatherIcon(CurrentCondition);
        string name = FormatWeatherLabel(CurrentCondition).ToUpperInvariant();
        string windStr = FormatWindReadingWithStatus(CurrentWindSpeedMps);
        int gripPercent = Mathf.RoundToInt(CurrentTraction * 100f);
        string gripNote = CurrentTraction < 0.90f ? "MOKRÁ DRÁHA" : "SUCHÝ POVRCH";
        return $"{icon} {name}  |  VÍTR {windStr}  |  TRAKCE {gripPercent}% ({gripNote})";
    }

    /// <summary>
    /// Formats compact in-race HUD indicator for minimal UI.
    /// </summary>
    public string GetRaceHudCompact()
    {
        string icon = GetWeatherIcon(CurrentCondition);
        int gripPercent = Mathf.RoundToInt(CurrentTraction * 100f);
        return $"{icon} {FormatWindReading(CurrentWindSpeedMps)} · GRIP {gripPercent}%";
    }

    public static string GetWeatherIcon(WeatherCondition cond)
    {
        return cond switch
        {
            WeatherCondition.Sunny => "☀️",
            WeatherCondition.Overcast => "☁️",
            WeatherCondition.Rain => "🌧️",
            WeatherCondition.Windy => "🌬️",
            _ => "☀️"
        };
    }

    public static string FormatWeatherLabel(WeatherCondition cond)
    {
        return cond switch
        {
            WeatherCondition.Sunny => "Slunečno",
            WeatherCondition.Overcast => "Zataženo",
            WeatherCondition.Rain => "Déšť",
            WeatherCondition.Windy => "Vítr",
            _ => "Slunečno"
        };
    }

    // ── Visual Rain & Puddle System in URP ──────────────────────────────────────
    /// <summary>
    /// Ensures procedural visual rain particles and wet track puddles are built in scene.
    /// </summary>
    public void EnsureVisualEffects(Transform parent)
    {
        if (_weatherVisualsRoot != null) return;

        var go = new GameObject("DynamicWeatherVisuals");
        go.transform.SetParent(parent, false);
        _weatherVisualsRoot = go.transform;

        BuildRainParticleSystem(_weatherVisualsRoot);
        BuildPuddleReflectionSurfaces(_weatherVisualsRoot);
        UpdateVisuals();
    }

    private void BuildRainParticleSystem(Transform parent)
    {
        var rainGo = new GameObject("ProceduralRainSystem");
        rainGo.transform.SetParent(parent, false);
        rainGo.transform.localPosition = new Vector3(0f, 9f, 0f);

        _rainParticleSystem = rainGo.AddComponent<ParticleSystem>();
        var main = _rainParticleSystem.main;
        main.loop = true;
        main.startLifetime = 1.3f;
        main.startSpeed = 15f;
        main.startSize = 0.03f;
        main.maxParticles = 800;
        main.simulationSpace = ParticleSystemSimulationSpace.Local;

        var emission = _rainParticleSystem.emission;
        emission.rateOverTime = 300f;

        var shape = _rainParticleSystem.shape;
        shape.shapeType = ParticleSystemShapeType.Box;
        shape.scale = new Vector3(20f, 1f, 30f);

        var vel = _rainParticleSystem.velocityOverLifetime;
        vel.enabled = true;
        vel.y = -14f;
        vel.x = -1.5f;

        var renderer = _rainParticleSystem.GetComponent<ParticleSystemRenderer>();
        renderer.renderMode = ParticleSystemRenderMode.Stretch;
        renderer.lengthScale = 2.6f;
        renderer.velocityScale = 0.16f;

        _rainParticleSystem.Play();
    }

    private void BuildPuddleReflectionSurfaces(Transform parent)
    {
        _puddleSurfaces.Clear();
        for (int i = 0; i < 6; i++)
        {
            var puddle = GameObject.CreatePrimitive(PrimitiveType.Cube);
            puddle.name = $"PuddleSurface_{i}";
            puddle.transform.SetParent(parent, false);
            puddle.transform.localPosition = new Vector3(-2.5f + i * 1.1f, 0.145f, -4f + i * 2.2f);
            puddle.transform.localScale = new Vector3(0.85f, 0.008f, 1.8f);
            puddle.transform.localRotation = Quaternion.Euler(0f, 15f + i * 8f, 0f);

            var col = puddle.GetComponent<Collider>();
            if (col != null) Destroy(col);

            var rend = puddle.GetComponent<Renderer>();
            if (rend != null)
            {
                var mat = rend.material;
                mat.color = new Color(0.48f, 0.78f, 0.95f, 0.35f);
            }

            _puddleSurfaces.Add(puddle);
        }
    }

    /// <summary>
    /// Updates rain particle emission rate and puddle reflections dynamically.
    /// Scaled by AdaptiveQualityScaler to maintain 60 FPS on mobile GPUs.
    /// </summary>
    public void UpdateVisuals()
    {
        // 1. Particle emission modulation with AdaptiveQualityScaler integration
        if (_rainParticleSystem != null)
        {
            var tier = AdaptiveQualityScaler.Instance != null
                ? AdaptiveQualityScaler.Instance.CurrentTier
                : QualityTier.Balanced;

            bool isRaining = CurrentRainIntensity > 0.05f;
            float particleMultiplier = AdaptiveQualityScaler.GetParticleCountMultiplier(tier, isRaining);

            var emission = _rainParticleSystem.emission;
            float targetRate = 350f * CurrentRainIntensity * particleMultiplier;
            emission.rateOverTime = targetRate;

            var main = _rainParticleSystem.main;
            main.maxParticles = Mathf.RoundToInt(800 * particleMultiplier);

            if (targetRate > 2f)
            {
                if (!_rainParticleSystem.isPlaying) _rainParticleSystem.Play();
            }
            else
            {
                if (_rainParticleSystem.isPlaying) _rainParticleSystem.Stop();
            }
        }

        // 2. Puddle specular reflections scaling
        for (int i = 0; i < _puddleSurfaces.Count; i++)
        {
            var puddle = _puddleSurfaces[i];
            if (puddle == null) continue;

            bool showPuddle = CurrentPuddleDepth > 0.05f;
            puddle.SetActive(showPuddle);

            if (showPuddle)
            {
                var rend = puddle.GetComponent<Renderer>();
                if (rend != null && rend.material != null)
                {
                    float alpha = Mathf.Clamp(CurrentPuddleDepth * 0.40f, 0.05f, 0.45f);
                    rend.material.color = new Color(0.48f, 0.78f, 0.95f, alpha);
                }
            }
        }

        // 3. Sync with WeatherVFXController if active in scene
        if (WeatherVFXController.Instance != null)
        {
            var vfxType = CurrentCondition switch
            {
                WeatherCondition.Rain => WeatherVFXController.WeatherType.Rain,
                WeatherCondition.Windy => WeatherVFXController.WeatherType.Wind,
                WeatherCondition.Overcast => WeatherVFXController.WeatherType.Overcast,
                _ => WeatherVFXController.WeatherType.Clear
            };
            WeatherVFXController.Instance.SetWeather(vfxType);
            if (vfxType == WeatherVFXController.WeatherType.Rain)
            {
                WeatherVFXController.Instance.SetRainIntensity(CurrentRainIntensity);
            }
        }
    }
}
