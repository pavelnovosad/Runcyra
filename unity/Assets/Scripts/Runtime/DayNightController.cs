using System;
using UnityEngine;

/// <summary>
/// Continuous 24-hour Day/Night Cycle Controller for RunCyra Olympic Stadium.
/// Synchronizes the celestial environment (sun elevation, azimuth, ambient sky tones, and floodlights)
/// with active race elapsed time or free-running simulation clock.
/// Drives StadiumLighting and procedural skybox parameters dynamically.
/// </summary>
public sealed class DayNightController : MonoBehaviour
{
    public static DayNightController Instance { get; private set; }

    [Header("Cycle Configuration")]
    [Range(0f, 1f)]
    [SerializeField] private float _timeOfDay01 = 0.50f; // 0.0=00:00 Midnight, 0.25=06:00 Sunrise, 0.5=12:00 Noon, 0.75=18:00 Sunset
    [SerializeField] private bool _isAutoCycling = false;
    [SerializeField] private float _cycleDurationMinutes = 12.0f; // 1 full 24h cycle in minutes

    public float TimeOfDay01
    {
        get => _timeOfDay01;
        set
        {
            _timeOfDay01 = Mathf.Repeat(value, 1.0f);
            ApplyCurrentTime();
        }
    }

    public float TimeHours24 => _timeOfDay01 * 24.0f;
    public bool IsAutoCycling
    {
        get => _isAutoCycling;
        set => _isAutoCycling = value;
    }
    public float CycleDurationMinutes
    {
        get => _cycleDurationMinutes;
        set => _cycleDurationMinutes = Mathf.Max(0.1f, value);
    }
    public StadiumLightingProfile CurrentProfile { get; private set; }

    // ── Auto-Installation ──────────────────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("DayNightController");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<DayNightController>();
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
        StadiumLighting.EnsureInstalled();
        ApplyCurrentTime();
    }

    private void OnDestroy()
    {
        if (Instance == this)
        {
            Instance = null;
        }
    }

    private void Update()
    {
        if (_isAutoCycling && Application.isPlaying)
        {
            float deltaDay = Time.deltaTime / (_cycleDurationMinutes * 60.0f);
            _timeOfDay01 = Mathf.Repeat(_timeOfDay01 + deltaDay, 1.0f);
            ApplyCurrentTime();
        }
    }

    // ── Pure Static Profile & Orbit Calculations ───────────────────────────────

    /// <summary>
    /// Computes smoothly interpolated StadiumLightingProfile for any point in the 24-hour cycle (0..1).
    /// Quadrants:
    ///   0.00 .. 0.25: Night (00:00) -> Sunrise (06:00)
    ///   0.25 .. 0.50: Sunrise (06:00) -> Noon (12:00)
    ///   0.50 .. 0.75: Noon (12:00) -> Sunset (18:00)
    ///   0.75 .. 1.00: Sunset (18:00) -> Night (24:00)
    /// </summary>
    public static StadiumLightingProfile CalculateProfileForNormalizedTime(float t01)
    {
        t01 = Mathf.Repeat(t01, 1.0f);

        var sunrise = StadiumLighting.GetPresetProfile(StadiumTimeOfDay.Sunrise);
        var noon = StadiumLighting.GetPresetProfile(StadiumTimeOfDay.Noon);
        var sunset = StadiumLighting.GetPresetProfile(StadiumTimeOfDay.Sunset);
        var night = StadiumLighting.GetPresetProfile(StadiumTimeOfDay.Night);

        if (t01 >= 0.25f && t01 < 0.50f)
        {
            float seg = (t01 - 0.25f) / 0.25f;
            return StadiumLighting.LerpProfiles(sunrise, noon, seg);
        }
        else if (t01 >= 0.50f && t01 < 0.75f)
        {
            float seg = (t01 - 0.50f) / 0.25f;
            return StadiumLighting.LerpProfiles(noon, sunset, seg);
        }
        else if (t01 >= 0.75f && t01 < 1.00f)
        {
            float seg = (t01 - 0.75f) / 0.25f;
            return StadiumLighting.LerpProfiles(sunset, night, seg);
        }
        else // 0.00 .. 0.25
        {
            float seg = t01 / 0.25f;
            return StadiumLighting.LerpProfiles(night, sunrise, seg);
        }
    }

    /// <summary>
    /// Pure calculation of race-synchronized normalized time of day.
    /// Maps race progression from startHour (e.g. 17:00 golden hour) to endHour (e.g. 20:30 evening night floodlights).
    /// </summary>
    public static float CalculateRaceNormalizedTime(float elapsedSeconds, float totalEstimatedSeconds, float startHour = 16.5f, float endHour = 20.0f)
    {
        float progress = Mathf.Clamp01(totalEstimatedSeconds > 0.001f ? elapsedSeconds / totalEstimatedSeconds : 0f);
        float currentHour = Mathf.Lerp(startHour, endHour, progress);
        return Mathf.Repeat(currentHour / 24.0f, 1.0f);
    }

    /// <summary>
    /// Calculates celestial sun rotation Euler angles (elevation and azimuth) for a given normalized time of day.
    /// </summary>
    public static Vector3 CalculateSunOrientation(float t01)
    {
        t01 = Mathf.Repeat(t01, 1.0f);
        // Azimuth: rotates 360 degrees around Y (East at dawn ~ 65 deg, South at noon ~ 175 deg, West at dusk ~ 265 deg)
        float azimuth = (t01 * 360f) - 25f;

        // Elevation: peaks at noon (around +68 deg), low at horizon during sunrise/sunset (+10 deg), negative/below horizon at night
        float elevation = Mathf.Sin((t01 - 0.25f) * Mathf.PI * 2f) * 65f;
        elevation = Mathf.Clamp(elevation, -20f, 75f);

        return new Vector3(elevation, azimuth, 0f);
    }

    // ── Synchronization with Race Time ─────────────────────────────────────────

    /// <summary>
    /// Synchronizes time of day with race progression.
    /// Useful for twilight or multi-lap championships where sunlight fades into floodlit night.
    /// </summary>
    public void SyncWithRaceTime(float elapsedSeconds, float totalEstimatedSeconds, float startHour = 16.5f, float endHour = 20.0f)
    {
        _timeOfDay01 = CalculateRaceNormalizedTime(elapsedSeconds, totalEstimatedSeconds, startHour, endHour);
        ApplyCurrentTime();
    }

    /// <summary>
    /// Applies active continuous lighting profile to StadiumLighting and active RenderSettings.
    /// </summary>
    public void ApplyCurrentTime()
    {
        var profile = CalculateProfileForNormalizedTime(_timeOfDay01);

        // Modulate with active weather dimming if WeatherManager is active
        if (WeatherManager.Instance != null && !WeatherManager.Instance.IsTransitioning)
        {
            var weather = WeatherManager.Instance.ActiveProfile;
            profile.sunIntensity *= weather.lightDimmingMultiplier;
            profile.fogColor = Color.Lerp(profile.fogColor, weather.fogColor, 0.75f);
            profile.fogDensity = Mathf.Max(profile.fogDensity, weather.fogDensity);
        }

        CurrentProfile = profile;

        if (StadiumLighting.Instance != null)
        {
            StadiumLighting.Instance.ApplyProfile(CurrentProfile);
        }
    }
}
