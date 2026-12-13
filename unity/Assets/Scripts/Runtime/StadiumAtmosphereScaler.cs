using System.Collections;
using UnityEngine;
using RunCyra.Camera;
using RunCyra.Stadium;
using RunCyra;

/// <summary>
/// Stadium atmosphere scaler — transforms the venue presentation dynamically
/// based on meet tier so that local club races feel intimate and Diamond League
/// feels like a different planet.
///
/// Controls:
///   – Crowd capacity (1,200 → 80,000)
///   – Floodlight intensity and color temperature
///   – Screen/scoreboard density and resolution label
///   – Sponsor banner count and category (local brands → global sponsors)
///   – Pre-race ceremony duration and complexity
///   – Camera rig quality (amateur zoom → broadcast tracking crane)
///   – Ambient audio scale (quiet track → stadium reverb)
///   – Broadcast HUD overlay quality
///   – LED track highlight intensity
///
/// Usage: call ScaleToTier(tierIndex) on scene load; it smoothly animates to target.
/// </summary>
public class StadiumAtmosphereScaler : MonoBehaviour
{
    public static StadiumAtmosphereScaler Instance { get; private set; }

    // ── References ─────────────────────────────────────────────────────────────
    [Header("Lighting")]
    public Light[] floodlights;
    public Gradient floodlightColorByTier;   // assigned in inspector

    [Header("LED / Scoreboard")]
    public GameObject[] scoreboardPanels;    // extra panels enabled at higher tiers
    public GameObject   mainScoreboard;

    [Header("Sponsor Banners")]
    public GameObject[] bannerGroups;        // each group = one banner loop around track

    [Header("Track Atmosphere")]
    public Renderer trackRenderer;
    public Renderer inFieldRenderer;

    [Header("Camera Rig")]
    public BroadcastCameraController cameraController;

    [Header("Crowd")]
    public CrowdSimulator crowdSimulator;

    [Header("Audio")]
    public RaceAudioService audioService;

    // ── Tier profiles ──────────────────────────────────────────────────────────
    private struct TierProfile
    {
        public string  tierName;
        public int     crowdCapacity;
        public float   floodlightIntensity;
        public float   floodlightColorTemp;  // 0=warm, 1=cool/white
        public int     scoreboardCount;
        public int     bannerGroupCount;
        public float   trackEmissionIntensity;
        public float   ceremonyDuration;     // pre-race ceremony seconds
        public bool    broadcastQuality;     // false=amateur, true=broadcast
        public float   ambientReverb;        // 0-1
        public string  announcerStyle;       // "local" | "national" | "broadcast"
    }

    private static readonly TierProfile[] Profiles =
    {
        // Local (tier 0)
        new TierProfile
        {
            tierName = "Local", crowdCapacity = 1_200, floodlightIntensity = 0.6f, floodlightColorTemp = 0.2f,
            scoreboardCount = 1, bannerGroupCount = 1, trackEmissionIntensity = 0.0f,
            ceremonyDuration = 5f, broadcastQuality = false, ambientReverb = 0.05f, announcerStyle = "local",
        },
        // Regional (tier 1)
        new TierProfile
        {
            tierName = "Regional", crowdCapacity = 5_000, floodlightIntensity = 0.75f, floodlightColorTemp = 0.3f,
            scoreboardCount = 1, bannerGroupCount = 2, trackEmissionIntensity = 0.1f,
            ceremonyDuration = 8f, broadcastQuality = false, ambientReverb = 0.12f, announcerStyle = "local",
        },
        // National (tier 2)
        new TierProfile
        {
            tierName = "National", crowdCapacity = 15_000, floodlightIntensity = 0.88f, floodlightColorTemp = 0.5f,
            scoreboardCount = 2, bannerGroupCount = 3, trackEmissionIntensity = 0.25f,
            ceremonyDuration = 14f, broadcastQuality = true, ambientReverb = 0.22f, announcerStyle = "national",
        },
        // Continental (tier 3)
        new TierProfile
        {
            tierName = "Continental", crowdCapacity = 35_000, floodlightIntensity = 1.05f, floodlightColorTemp = 0.65f,
            scoreboardCount = 3, bannerGroupCount = 4, trackEmissionIntensity = 0.45f,
            ceremonyDuration = 22f, broadcastQuality = true, ambientReverb = 0.35f, announcerStyle = "broadcast",
        },
        // World (tier 4)
        new TierProfile
        {
            tierName = "World", crowdCapacity = 60_000, floodlightIntensity = 1.25f, floodlightColorTemp = 0.80f,
            scoreboardCount = 4, bannerGroupCount = 5, trackEmissionIntensity = 0.70f,
            ceremonyDuration = 35f, broadcastQuality = true, ambientReverb = 0.55f, announcerStyle = "broadcast",
        },
        // Diamond (tier 5)
        new TierProfile
        {
            tierName = "Diamond", crowdCapacity = 80_000, floodlightIntensity = 1.50f, floodlightColorTemp = 1.0f,
            scoreboardCount = 5, bannerGroupCount = 6, trackEmissionIntensity = 1.00f,
            ceremonyDuration = 50f, broadcastQuality = true, ambientReverb = 0.70f, announcerStyle = "broadcast",
        },
    };

    // ── Runtime state ──────────────────────────────────────────────────────────
    private int _currentTierIdx = 0;
    private Coroutine _scaleRoutine;

    // Cached base values
    private float[] _baseFloodlightIntensity;

    void Awake()
    {
        if (Instance != null && Instance != this) { Destroy(gameObject); return; }
        Instance = this;

        if (floodlights != null)
        {
            _baseFloodlightIntensity = new float[floodlights.Length];
            for (int i = 0; i < floodlights.Length; i++)
                _baseFloodlightIntensity[i] = floodlights[i] != null ? floodlights[i].intensity : 1f;
        }
    }

    // ── Public API ─────────────────────────────────────────────────────────────

    /// <summary>Instantly snap to tier (use on initial scene load).</summary>
    public void SnapToTier(int tierIdx)
    {
        _currentTierIdx = Mathf.Clamp(tierIdx, 0, Profiles.Length - 1);
        ApplyProfile(Profiles[_currentTierIdx], 1f);
    }

    /// <summary>Smooth animated transition to tier over transitionDuration seconds.</summary>
    public void ScaleToTier(int tierIdx, float transitionDuration = 2.5f)
    {
        int clamped = Mathf.Clamp(tierIdx, 0, Profiles.Length - 1);
        if (_scaleRoutine != null) StopCoroutine(_scaleRoutine);
        _scaleRoutine = StartCoroutine(TransitionToTier(clamped, transitionDuration));
    }

    /// <summary>Get current tier index.</summary>
    public int CurrentTier => _currentTierIdx;

    /// <summary>Get crowd capacity for current tier.</summary>
    public int GetCrowdCapacity() => Profiles[_currentTierIdx].crowdCapacity;

    /// <summary>Get ceremony duration for UI countdown.</summary>
    public float GetCeremonyDuration() => Profiles[_currentTierIdx].ceremonyDuration;

    /// <summary>Returns tier display name.</summary>
    public string GetTierName() => Profiles[_currentTierIdx].tierName;

    // ── Pre-race ceremony ──────────────────────────────────────────────────────
    /// <summary>
    /// Runs the pre-race ceremony sequence appropriate to the tier.
    /// Higher tiers get longer ceremonies with more dramatic light shows.
    /// </summary>
    public IEnumerator PlayPreRaceCeremony(string eventName, string[] athleteNames)
    {
        var profile = Profiles[_currentTierIdx];

        if (profile.broadcastQuality)
        {
            // Floodlight dramatic dim + relight
            yield return FloodlightDramaSequence(profile);
        }

        // Athlete introductions
        float introTime = Mathf.Min(profile.ceremonyDuration, athleteNames.Length * 2.5f);
        float perAthlete= introTime / Mathf.Max(1, athleteNames.Length);

        for (int i = 0; i < athleteNames.Length; i++)
        {
            // Signal to HUD/announcer service
            GameLog.Log($"[Ceremony] Introducing: {athleteNames[i]}");
            yield return new WaitForSeconds(perAthlete);
        }

        // Final atmosphere build
        if (_currentTierIdx >= 3)  // continental+
        {
            crowdSimulator?.TriggerMexicanWave(0f, 90f);
            yield return new WaitForSeconds(3.5f);
            crowdSimulator?.StopWave();
        }

        yield return new WaitForSeconds(1.5f);
    }

    // ── Transition coroutine ───────────────────────────────────────────────────
    private IEnumerator TransitionToTier(int targetTierIdx, float duration)
    {
        var fromProfile = Profiles[_currentTierIdx];
        var toProfile   = Profiles[targetTierIdx];
        _currentTierIdx = targetTierIdx;

        float t = 0f;
        while (t < duration)
        {
            t += Time.deltaTime;
            float lerp = Mathf.SmoothStep(0f, 1f, t / duration);
            ApplyProfileLerp(fromProfile, toProfile, lerp);
            yield return null;
        }

        ApplyProfile(toProfile, 1f);
    }

    // ── Profile application ────────────────────────────────────────────────────
    private void ApplyProfile(TierProfile profile, float blend)
    {
        ApplyFloodlights(profile.floodlightIntensity, profile.floodlightColorTemp);
        ApplyScoreboards(profile.scoreboardCount);
        ApplyBanners(profile.bannerGroupCount);
        ApplyTrackEmission(profile.trackEmissionIntensity);

        if (crowdSimulator != null)
        {
            crowdSimulator.stadiumTier = _currentTierIdx;
            crowdSimulator.SetCapacity(Mathf.Lerp(0.05f, 1.0f, blend));
        }
    }

    private void ApplyProfileLerp(TierProfile from, TierProfile to, float t)
    {
        ApplyFloodlights(
            Mathf.Lerp(from.floodlightIntensity, to.floodlightIntensity, t),
            Mathf.Lerp(from.floodlightColorTemp,  to.floodlightColorTemp,  t)
        );
        ApplyTrackEmission(Mathf.Lerp(from.trackEmissionIntensity, to.trackEmissionIntensity, t));
        // Scoreboard and banners switch at 50%
        if (t > 0.5f)
        {
            ApplyScoreboards(to.scoreboardCount);
            ApplyBanners(to.bannerGroupCount);
        }
    }

    private void ApplyFloodlights(float intensity, float colorTemp)
    {
        if (floodlights == null) return;
        for (int i = 0; i < floodlights.Length; i++)
        {
            if (floodlights[i] == null) continue;
            floodlights[i].intensity    = intensity;
            // Color temp: warm orange (4000K) to cool white (6000K)
            float r = Mathf.Lerp(1.0f, 0.9f, colorTemp);
            float g = Mathf.Lerp(0.85f,1.0f, colorTemp);
            float b = Mathf.Lerp(0.6f, 1.0f, colorTemp);
            floodlights[i].color = new Color(r, g, b);
        }
    }

    private void ApplyScoreboards(int count)
    {
        if (scoreboardPanels == null) return;
        for (int i = 0; i < scoreboardPanels.Length; i++)
        {
            if (scoreboardPanels[i] != null)
                scoreboardPanels[i].SetActive(i < count);
        }
    }

    private void ApplyBanners(int count)
    {
        if (bannerGroups == null) return;
        for (int i = 0; i < bannerGroups.Length; i++)
        {
            if (bannerGroups[i] != null)
                bannerGroups[i].SetActive(i < count);
        }
    }

    private void ApplyTrackEmission(float intensity)
    {
        if (trackRenderer == null) return;
        foreach (var mat in trackRenderer.materials)
        {
            if (mat.HasProperty("_EmissionIntensity"))
                mat.SetFloat("_EmissionIntensity", intensity);
        }
    }

    private IEnumerator FloodlightDramaSequence(TierProfile profile)
    {
        // Dim to near-black, then relight dramatically
        float targetIntensity = profile.floodlightIntensity;
        float t = 0f;
        while (t < 1.2f)
        {
            t += Time.deltaTime;
            ApplyFloodlights(Mathf.Lerp(targetIntensity, 0.05f, t / 1.2f), profile.floodlightColorTemp);
            yield return null;
        }

        yield return new WaitForSeconds(0.8f);

        t = 0f;
        while (t < 1.0f)
        {
            t += Time.deltaTime;
            float ease = 1f - Mathf.Pow(1f - t / 1.0f, 3f);
            ApplyFloodlights(Mathf.Lerp(0.05f, targetIntensity * 1.15f, ease), profile.floodlightColorTemp);
            yield return null;
        }

        // Settle to normal
        ApplyFloodlights(targetIntensity, profile.floodlightColorTemp);
    }

}
