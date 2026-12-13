using System.Collections;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Drives photorealistic wet/weather material states on all tracked renderers.
///
/// Works alongside WeatherLightingPresetService:
///   - When a weather transition happens, smoothly drives _WetFactor on track,
///     concrete, and all URP/Lit materials found on stadium geometry.
///   - Also updates PhotorealisticRenderer post-processing wet blend.
///   - Registers itself automatically via RuntimeInitializeOnLoadMethod.
///
/// Usage from other systems:
///   DynamicWeatherMaterialController.Instance.SetWeather("rain", 0.9f, duration: 3f);
///   DynamicWeatherMaterialController.Instance.SetTimeOfDay(18.5f);
/// </summary>
[DefaultExecutionOrder(-100)]
public sealed class DynamicWeatherMaterialController : MonoBehaviour
{
    public static DynamicWeatherMaterialController Instance { get; private set; }

    public float CurrentWet => _currentWet;

    // Minimum wet factor lerp speed (units/second) even when duration is very long
    private const float MinWetLerpSpeed = 0.02f;

    private float _targetWet;
    private float _currentWet;
    private float _wetLerpSpeed = MinWetLerpSpeed;  // recomputed each SetWeather call
    private float _targetTimeOfDay = 14f;   // 2 PM default

    // All wet-capable materials found in the scene
    private readonly List<Material> _wetMaterials = new();

    private void Awake()
    {
        if (Instance != null && Instance != this) { Destroy(gameObject); return; }
        Instance = this;
        DontDestroyOnLoad(gameObject);
    }

    private void Start() => StartCoroutine(_ScanLoop());

    // ── Public API ─────────────────────────────────────────────────────────────

    /// <param name="weatherId">clear / rain / overcast / cold / hot</param>
    /// <param name="wetTarget">0 = dry, 1 = soaked</param>
    /// <param name="duration">Transition time in seconds (0 = instant)</param>
    public void SetWeather(string weatherId, float wetTarget, float duration = 2f)
    {
        _targetWet = Mathf.Clamp01(wetTarget);
        if (duration <= 0f)
        {
            _currentWet = _targetWet;
            _FlushWet();
            return;
        }
        // Compute a lerp speed that reaches the target in exactly `duration` seconds.
        // Clamped to a minimum so very long durations don't produce invisible movement.
        float delta = Mathf.Abs(_targetWet - _currentWet);
        _wetLerpSpeed = Mathf.Max(MinWetLerpSpeed, delta / Mathf.Max(0.01f, duration));
    }

    public void SetTimeOfDay(float hour)
    {
        _targetTimeOfDay = hour;
        PhotorealisticRenderer.Instance?.SetTimeOfDay(hour);
    }

    public void SetFocusDistance(float metres)
        => PhotorealisticRenderer.Instance?.SetFocusDistance(metres);

    public void SetRaceIntensity(float t)
        => PhotorealisticRenderer.Instance?.SetRaceIntensity(t);

    // ── Update loop ────────────────────────────────────────────────────────────
    private void Update()
    {
        if (Mathf.Approximately(_currentWet, _targetWet)) return;
        _currentWet = Mathf.MoveTowards(_currentWet, _targetWet, _wetLerpSpeed * Time.deltaTime);
        _FlushWet();
    }

    private void _FlushWet()
    {
        foreach (var mat in _wetMaterials)
            RealisticMaterialLibrary.ApplyWetFactor(mat, _currentWet);
        PhotorealisticRenderer.Instance?.SetWetEnvironment(_currentWet);
    }

    // ── Coroutine: re-scan for wet materials every 5 seconds ──────────────────
    private IEnumerator _ScanLoop()
    {
        while (true)
        {
            _ScanMaterials();
            yield return new WaitForSeconds(5f);
        }
    }

    private void _ScanMaterials()
    {
        _wetMaterials.Clear();

        // Add our library singletons if they exist
        void TryAdd(Material m) { if (m != null && !_wetMaterials.Contains(m)) _wetMaterials.Add(m); }

        TryAdd(RealisticMaterialLibrary.TartanTrack());
        TryAdd(RealisticMaterialLibrary.StadiumConcrete());
        TryAdd(RealisticMaterialLibrary.HotRolledSteel());
        TryAdd(RealisticMaterialLibrary.GalvanisedSteel());

        // Scan all scene renderers for materials that support _WetFactor
        foreach (var r in FindObjectsByType<Renderer>())
        {
            foreach (var mat in r.sharedMaterials)
            {
                if (mat == null) continue;
                if (mat.HasFloat("_WetFactor") || mat.HasFloat("_Smoothness"))
                {
                    // Avoid duplicates
                    if (!_wetMaterials.Contains(mat))
                        _wetMaterials.Add(mat);
                }
            }
        }
    }
}
