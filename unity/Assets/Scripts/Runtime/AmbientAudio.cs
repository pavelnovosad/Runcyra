using System;
using UnityEngine;
using RunCyra;

/// <summary>
/// Predefined acoustic zones across the Olympic Stadium.
/// </summary>
public enum StadiumAudioZoneType
{
    CrowdBowl = 0,    // General spectator murmur & roar
    WindTrack = 1,    // Track surface wind & atmospheric gusts
    StarterGun = 2,   // Starting blocks & electronic starter pistol crack
    FinishLine = 3    // Finish straight, timing sensors & grandstand ovation
}

/// <summary>
/// Calculated volume and mix gains for stadium acoustic zones.
/// </summary>
[Serializable]
public struct StadiumAudioMixGains
{
    public float crowdGain;
    public float windGain;
    public float starterGunGain;
    public float finishLineGain;
    public float rainGain;
    public float fogMuffleFactor;
    public float masterVolume;
}

/// <summary>
/// Positional 3D Stadium Ambient Audio Manager.
/// Manages spatial sound zones (Crowd, Wind, Starter Gun, Finish Line) with distance-based
/// attenuation and dynamic mixer gains driven by listener position and race events.
/// </summary>
public sealed class AmbientAudio : MonoBehaviour
{
    public static AmbientAudio Instance { get; private set; }

    [Header("Zone Centers & Radii")]
    [SerializeField] private Vector3 _crowdCenter = new Vector3(0f, 6f, 50f);
    [SerializeField] private float _crowdInnerRadius = 35.0f;
    [SerializeField] private float _crowdOuterRadius = 120.0f;

    [SerializeField] private Vector3 _starterGunCenter = new Vector3(0f, 1.2f, 0f); // Start line
    [SerializeField] private float _starterGunInnerRadius = 6.0f;
    [SerializeField] private float _starterGunOuterRadius = 45.0f;

    [SerializeField] private Vector3 _finishLineCenter = new Vector3(0f, 1.2f, 100f); // Finish line
    [SerializeField] private float _finishLineInnerRadius = 10.0f;
    [SerializeField] private float _finishLineOuterRadius = 65.0f;

    [Header("Master Settings")]
    [Range(0f, 1f)] [SerializeField] private float _masterVolume = 1.0f;

    [Header("Weather Acoustics")]
    [Range(0f, 1f)] [SerializeField] private float _rainIntensity = 0f;
    [Range(0f, 1f)] [SerializeField] private float _fogMuffleFactor = 0f;

    public StadiumAudioMixGains CurrentMix { get; private set; }
    public Vector3 CrowdCenter => _crowdCenter;
    public Vector3 StarterGunCenter => _starterGunCenter;
    public Vector3 FinishLineCenter => _finishLineCenter;
    public float RainIntensity => _rainIntensity;
    public float FogMuffleFactor => _fogMuffleFactor;

    // ── Audio Sources ──────────────────────────────────────────────────────────
    private AudioSource _crowdAudioSource;
    private AudioSource _windAudioSource;
    private AudioSource _starterGunAudioSource;
    private AudioSource _finishLineAudioSource;
    private AudioSource _rainAudioSource;

    private Transform _listenerTransform;

    // ── Auto-Installation ──────────────────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("AmbientAudio");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<AmbientAudio>();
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
        SetupAudioSources();
    }

    private void OnDestroy()
    {
        if (Instance == this)
        {
            Instance = null;
        }
    }

    // ── Pure Static Calculation Methods ────────────────────────────────────────

    /// <summary>
    /// Calculates smooth cubic Hermite volume attenuation based on distance from zone origin.
    /// Returns 1.0 inside innerRadius, 0.0 outside outerRadius, with smooth falloff between.
    /// </summary>
    public static float CalculateZoneAttenuation(Vector3 listenerPos, Vector3 zoneCenter, float innerRadius, float outerRadius)
    {
        if (outerRadius <= innerRadius) outerRadius = innerRadius + 0.001f;

        float dist = Vector3.Distance(listenerPos, zoneCenter);
        if (dist <= innerRadius) return 1.0f;
        if (dist >= outerRadius) return 0.0f;

        float normalized = (dist - innerRadius) / (outerRadius - innerRadius);
        // Smoothstep falloff
        return 1.0f - (normalized * normalized * (3.0f - (2.0f * normalized)));
    }

    /// <summary>
    /// Calculates wind volume gain based on wind speed in m/s and altitude.
    /// Scales up with strong headwinds or elevated camera perspectives.
    /// </summary>
    public static float CalculateWindGain(Vector3 listenerPos, float windSpeedMps)
    {
        float absWind = Mathf.Abs(windSpeedMps);
        float baseGain = Mathf.Clamp01(absWind / 4.0f); // 4 m/s is strong wind
        float altitudeGain = Mathf.Clamp01((listenerPos.y - 1.5f) / 25.0f) * 0.35f;
        return Mathf.Clamp01((baseGain * 0.75f) + altitudeGain);
    }

    /// <summary>
    /// Pure calculation of complete multi-zone audio mix for a given listener position.
    /// Modulates crowd and finish line audio in dense fog, and adds rain ambient layer.
    /// </summary>
    public static StadiumAudioMixGains CalculateAudioMix(
        Vector3 listenerPos,
        Vector3 crowdCenter, float crowdInnerR, float crowdOuterR,
        Vector3 starterGunCenter, float starterInnerR, float starterOuterR,
        Vector3 finishLineCenter, float finishInnerR, float finishOuterR,
        float windSpeedMps,
        float masterVolume = 1.0f,
        float rainIntensity01 = 0f,
        float fogMuffleFactor01 = 0f)
    {
        float crowd = CalculateZoneAttenuation(listenerPos, crowdCenter, crowdInnerR, crowdOuterR);
        float starter = CalculateZoneAttenuation(listenerPos, starterGunCenter, starterInnerR, starterOuterR);
        float finish = CalculateZoneAttenuation(listenerPos, finishLineCenter, finishInnerR, finishOuterR);
        float wind = CalculateWindGain(listenerPos, windSpeedMps);

        // Acoustic dampening / muffling from fog and precipitation
        float muffle = Mathf.Clamp01(fogMuffleFactor01);
        float crowdMuffled = crowd * (1.0f - (muffle * 0.40f));
        float finishMuffled = finish * (1.0f - (muffle * 0.45f));
        float rain = Mathf.Clamp01(rainIntensity01) * 0.85f * masterVolume;

        return new StadiumAudioMixGains
        {
            crowdGain = crowdMuffled * masterVolume,
            windGain = wind * masterVolume,
            starterGunGain = starter * masterVolume,
            finishLineGain = finishMuffled * masterVolume,
            rainGain = rain,
            fogMuffleFactor = muffle,
            masterVolume = masterVolume
        };
    }

    /// <summary>
    /// Updates active weather acoustics (rain volume and fog low-pass muffling).
    /// </summary>
    public void SetWeatherAcoustics(float rainIntensity01, float fogMuffleFactor01)
    {
        _rainIntensity = Mathf.Clamp01(rainIntensity01);
        _fogMuffleFactor = Mathf.Clamp01(fogMuffleFactor01);
    }

    // ── Audio Source Setup & Update ───────────────────────────────────────────

    private void SetupAudioSources()
    {
        _crowdAudioSource = CreateZoneSource("AudioSource_Crowd", _crowdCenter, true);
        _windAudioSource = CreateZoneSource("AudioSource_Wind", transform.position, true);
        _starterGunAudioSource = CreateZoneSource("AudioSource_StarterGun", _starterGunCenter, false);
        _finishLineAudioSource = CreateZoneSource("AudioSource_FinishLine", _finishLineCenter, true);
        _rainAudioSource = CreateZoneSource("AudioSource_Rain", transform.position, true);
    }

    private AudioSource CreateZoneSource(string name, Vector3 pos, bool loop)
    {
        var go = new GameObject(name);
        go.transform.SetParent(transform, false);
        go.transform.position = pos;

        var src = go.AddComponent<AudioSource>();
        src.spatialBlend = 0.65f; // Hybrid 3D positional and ambient
        src.playOnAwake = false;
        src.loop = loop;
        src.volume = 0f;
        return src;
    }

    public void PlayStarterGun()
    {
        if (_starterGunAudioSource != null)
        {
            _starterGunAudioSource.pitch = UnityEngine.Random.Range(0.96f, 1.04f);
            _starterGunAudioSource.PlayOneShot(GetOrCreateGunAudioClip());
        }
    }

    private static AudioClip _cachedGunClip;
    private static AudioClip GetOrCreateGunAudioClip()
    {
        if (_cachedGunClip != null) return _cachedGunClip;

        // Procedural crisp transient pop + reverberation decay
        int samples = 22050; // 0.5 sec at 44.1 kHz
        float[] data = new float[samples];
        for (int i = 0; i < samples; i++)
        {
            float t = i / 44100f;
            float decay = Mathf.Exp(-t * 22f);
            float noise = (UnityEngine.Random.value * 2f) - 1f;
            float punch = Mathf.Sin(2f * Mathf.PI * 180f * t) * Mathf.Exp(-t * 40f);
            data[i] = ((noise * 0.6f) + (punch * 0.4f)) * decay;
        }

        _cachedGunClip = AudioClip.Create("Procedural_StarterGun_Crack", samples, 1, 44100, false);
        _cachedGunClip.SetData(data, 0);
        return _cachedGunClip;
    }

    private void Update()
    {
        if (_listenerTransform == null)
        {
            if (Camera.main != null) _listenerTransform = Camera.main.transform;
            else return;
        }

        Vector3 listenerPos = _listenerTransform.position;
        float windSpeed = 1.0f;

        if (WeatherManager.Instance != null)
        {
            windSpeed = WeatherManager.Instance.ActiveProfile.windSpeedMps;
            _rainIntensity = WeatherManager.Instance.ActiveProfile.rainIntensity01;
            _fogMuffleFactor = WeatherManager.Instance.ActiveProfile.acousticMuffleFactor01;
        }
        else if (WeatherController.Instance != null)
        {
            windSpeed = WeatherController.Instance.CurrentWindSpeedMps;
        }

        CurrentMix = CalculateAudioMix(
            listenerPos,
            _crowdCenter, _crowdInnerRadius, _crowdOuterRadius,
            _starterGunCenter, _starterGunInnerRadius, _starterGunOuterRadius,
            _finishLineCenter, _finishLineInnerRadius, _finishLineOuterRadius,
            windSpeed,
            _masterVolume,
            _rainIntensity,
            _fogMuffleFactor);

        if (_crowdAudioSource != null) _crowdAudioSource.volume = CurrentMix.crowdGain;
        if (_windAudioSource != null) _windAudioSource.volume = CurrentMix.windGain;
        if (_starterGunAudioSource != null) _starterGunAudioSource.volume = CurrentMix.starterGunGain;
        if (_finishLineAudioSource != null) _finishLineAudioSource.volume = CurrentMix.finishLineGain;
        if (_rainAudioSource != null) _rainAudioSource.volume = CurrentMix.rainGain;
    }
}
