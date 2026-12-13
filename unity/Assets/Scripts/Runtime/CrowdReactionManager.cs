using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;
using RunCyra.Stadium;
using RunCyra.VFX;

/// <summary>
/// Crowd reaction states during race events.
/// </summary>
public enum CrowdReactionType
{
    Idle = 0,               // Standard neutral audience murmur
    Cheer = 1,              // Elevated cheer and applause (pacing / good split)
    Ovation = 2,            // Huge roar / standing ovation (personal best / record)
    Gasp = 3,               // Collective gasp / groan upon false start or fault
    MexicanWave = 4,        // Synchronized wave around stadium bowl when athlete leads
    VictoryCelebration = 5  // Gold medal victory with fireworks and confetti burst
}

/// <summary>
/// Dynamic stadium lighting presets.
/// </summary>
public enum StadiumLightingPreset
{
    Day = 0,    // Jasný den (high sun, crisp shadows, natural blue sky)
    Dusk = 1,   // Zlatá hodinka / soumrak (warm amber directional, purple horizon, early floodlights)
    Night = 2   // Noční mítink (deep indigo sky, 100% broadcast floodlights, volumetric light shafts)
}

/// <summary>
/// Detailed photometric parameters for stadium lighting.
/// </summary>
[Serializable]
public struct LightingPresetData
{
    public Color skyColor;
    public Color horizonColor;
    public Color groundColor;
    public float ambientIntensity;
    public Color directionalLightColor;
    public float directionalIntensity;
    public Vector3 directionalRotation;
    public Color fogColor;
    public float fogDensity;
    public float floodlightIntensity;
    public bool floodlightsActive;
    public string displayName;
}

/// <summary>
/// Crowd Reactions & Stadium Atmosphere Manager for RunCyra Stadium.
/// 
/// Coordinates:
/// 1. Crowd reactions:
///    - Cheer / roar on Personal Best (PB) and finish line crosses
///    - Collective gasp / groan on false starts
///    - Mexican wave around stadium stands when the player takes the lead
/// 2. Dynamic stadium lighting with Day / Dusk / Night presets
/// 3. Confetti burst and victory celebration VFX
/// 4. Integration with StadiumRaceController, CrowdSimulator, and Audio systems
/// </summary>
public sealed class CrowdReactionManager : MonoBehaviour
{
    public static CrowdReactionManager Instance { get; private set; }

    // ── Reaction State ─────────────────────────────────────────────────────────
    public CrowdReactionType CurrentReaction { get; private set; } = CrowdReactionType.Idle;
    public StadiumLightingPreset CurrentLighting { get; private set; } = StadiumLightingPreset.Day;

    public float CheerIntensity { get; private set; } = 0.0f;       // 0..1
    public float GaspIntensity { get; private set; } = 0.0f;        // 0..1 (collective groan on false start)
    public bool IsWaveActive { get; private set; } = false;         // Mexican wave
    public float WaveCurrentAngleDeg { get; private set; } = 0.0f;  // 0..360 deg
    public float WaveSpeedDegPerSec { get; private set; } = 80.0f;
    public bool IsConfettiActive { get; private set; } = false;
    public int ConfettiCount { get; private set; } = 0;
    public bool IsAthleteLeading { get; private set; } = false;
    public float LeadDistanceMeters { get; private set; } = 0.0f;

    // ── Events ─────────────────────────────────────────────────────────────────
    public event Action<CrowdReactionType> OnReactionTriggered;
    public event Action<StadiumLightingPreset> OnLightingChanged;
    public event Action<bool> OnConfettiTriggered;

    // ── Internal VFX Elements ──────────────────────────────────────────────────
    private ParticleSystem _confettiParticleSystem;
    private GameObject _confettiRoot;
    private Coroutine _confettiRoutine;

    // ── Lifecycle & Auto-Installation ──────────────────────────────────────────
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("CrowdReactionManager");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<CrowdReactionManager>();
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
        ApplyLightingPreset(StadiumLightingPreset.Day);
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
        StepReactions(Time.deltaTime);
    }

    /// <summary>
    /// Deterministic update step callable from frame loop or unit tests.
    /// </summary>
    public void StepReactions(float dt)
    {
        // 1. Decay gasp intensity smoothly towards 0
        if (GaspIntensity > 0f)
        {
            GaspIntensity = Mathf.Max(0f, GaspIntensity - dt * 0.45f);
            if (GaspIntensity <= 0.01f && CurrentReaction == CrowdReactionType.Gasp)
            {
                CurrentReaction = CrowdReactionType.Idle;
            }
        }

        // 2. Advance Mexican wave angle around stadium bowl
        if (IsWaveActive)
        {
            WaveCurrentAngleDeg = (WaveCurrentAngleDeg + WaveSpeedDegPerSec * dt) % 360f;
        }

        // 3. Gentle cheer decay when idle
        if (CurrentReaction == CrowdReactionType.Cheer && !IsAthleteLeading)
        {
            CheerIntensity = Mathf.Max(0.2f, CheerIntensity - dt * 0.15f);
        }
    }

    // ── Race Event Handlers ────────────────────────────────────────────────────
    /// <summary>
    /// Triggered when an athlete crosses the finish line.
    /// Evaluates victory, Personal Best (PB), and stadium roar.
    /// </summary>
    public void OnFinishLine(bool isPersonalBest, int place)
    {
        bool isWinner = place <= 1;

        if (isWinner && isPersonalBest)
        {
            // Golden victory + PB: maximum ovation + victory celebration
            CurrentReaction = CrowdReactionType.VictoryCelebration;
            CheerIntensity = 1.0f;
            GaspIntensity = 0f;
            TriggerVictoryConfetti(Vector3.zero, 350);

            CrowdSimulator.Instance?.SetCheerState(CrowdSimulator.CheerLevel.Ovation);
            PlayAudioEvent(AudioEventService.AudioEventType.CrowdCheer);
            NotifyRaceAudioFinish(true, place);
        }
        else if (isPersonalBest)
        {
            // Personal Best without 1st place: loud ovation
            CurrentReaction = CrowdReactionType.Ovation;
            CheerIntensity = 0.95f;
            GaspIntensity = 0f;

            CrowdSimulator.Instance?.SetCheerState(CrowdSimulator.CheerLevel.Ovation);
            PlayAudioEvent(AudioEventService.AudioEventType.CrowdCheer);
            NotifyRaceAudioFinish(true, place);
        }
        else if (isWinner)
        {
            // Race winner: celebration with confetti
            CurrentReaction = CrowdReactionType.VictoryCelebration;
            CheerIntensity = 0.90f;
            GaspIntensity = 0f;
            TriggerVictoryConfetti(Vector3.zero, 250);

            CrowdSimulator.Instance?.SetCheerState(CrowdSimulator.CheerLevel.Cheer);
            PlayAudioEvent(AudioEventService.AudioEventType.CrowdCheer);
            NotifyRaceAudioFinish(false, place);
        }
        else
        {
            // General finish
            CurrentReaction = CrowdReactionType.Cheer;
            CheerIntensity = Mathf.Clamp(0.70f - (place * 0.05f), 0.40f, 0.70f);
            GaspIntensity = 0f;

            CrowdSimulator.Instance?.SetCheerState(CrowdSimulator.CheerLevel.Cheer);
            NotifyRaceAudioFinish(false, place);
        }

        OnReactionTriggered?.Invoke(CurrentReaction);
    }

    /// <summary>
    /// Triggered when an athlete makes a false start (chybný start).
    /// Audience lets out a collective gasp / groan, resets cheer, and quietens stands.
    /// </summary>
    public void OnFalseStart()
    {
        CurrentReaction = CrowdReactionType.Gasp;
        GaspIntensity = 1.0f;
        CheerIntensity = 0.02f;

        StopMexicanWave();

        // Hush audience in audio & crowd simulation
        CrowdSimulator.Instance?.SetCheerState(CrowdSimulator.CheerLevel.Idle);
        PlayAudioEvent(AudioEventService.AudioEventType.CrowdHush);
        NotifyRaceAudioHush();

        OnReactionTriggered?.Invoke(CrowdReactionType.Gasp);
    }

    private void PlayAudioEvent(string eventType)
    {
        var audioService = FindAnyObjectByType<AudioEventService>();
        audioService?.Play(eventType);
    }

    private void NotifyRaceAudioFinish(bool isPB, int place)
    {
        var raceAudio = FindAnyObjectByType<RaceAudioService>();
        raceAudio?.CheerFinish(isPB, place);
    }

    private void NotifyRaceAudioHush()
    {
        var raceAudio = FindAnyObjectByType<RaceAudioService>();
        raceAudio?.QuietForStart();
    }

    /// <summary>
    /// Monitors athlete position in the field. When the athlete is leading by >= 0.5m,
    /// triggers a Mexican wave around the stands. When lead is lost, stops the wave.
    /// </summary>
    public void OnAthleteLeadChanged(bool isLeading, float leadDistanceMeters)
    {
        IsAthleteLeading = isLeading;
        LeadDistanceMeters = leadDistanceMeters;

        if (isLeading && leadDistanceMeters >= 0.5f)
        {
            if (!IsWaveActive)
            {
                StartMexicanWave(80.0f);
            }
        }
        else if (!isLeading && IsWaveActive)
        {
            StopMexicanWave();
        }
    }

    /// <summary>
    /// Starts a synchronized Mexican wave around the stadium stands.
    /// </summary>
    public void StartMexicanWave(float speedDegPerSec = 80.0f)
    {
        IsWaveActive = true;
        WaveSpeedDegPerSec = speedDegPerSec;
        WaveCurrentAngleDeg = 0.0f;
        CurrentReaction = CrowdReactionType.MexicanWave;
        CheerIntensity = Mathf.Max(CheerIntensity, 0.75f);

        CrowdSimulator.Instance?.TriggerMexicanWave(0f, speedDegPerSec);
        OnReactionTriggered?.Invoke(CrowdReactionType.MexicanWave);
    }

    /// <summary>
    /// Stops the active Mexican wave.
    /// </summary>
    public void StopMexicanWave()
    {
        if (!IsWaveActive) return;

        IsWaveActive = false;
        CrowdSimulator.Instance?.StopWave();

        if (CurrentReaction == CrowdReactionType.MexicanWave)
        {
            CurrentReaction = CrowdReactionType.Idle;
        }
    }

    // ── Victory Confetti VFX ───────────────────────────────────────────────────
    /// <summary>
    /// Triggers celebratory confetti burst over the finish straight / podium.
    /// </summary>
    public void TriggerVictoryConfetti(Vector3 origin = default, int burstCount = 250)
    {
        IsConfettiActive = true;
        ConfettiCount = burstCount;

        EnsureConfettiParticleSystem();

        if (_confettiParticleSystem != null)
        {
            if (origin != default)
            {
                _confettiParticleSystem.transform.position = origin + Vector3.up * 4.5f;
            }

            var emitParams = new ParticleSystem.EmitParams();
            _confettiParticleSystem.Emit(emitParams, burstCount);
            if (!_confettiParticleSystem.isPlaying) _confettiParticleSystem.Play();
        }

        // Trigger existing RaceVFX celebration sequence if active in scene
        RaceVFXController.Instance?.OnFinishLineCross(1, true);

        if (_confettiRoutine != null) StopCoroutine(_confettiRoutine);
        if (Application.isPlaying)
        {
            _confettiRoutine = StartCoroutine(ConfettiAutoCleanup(6.0f));
        }

        OnConfettiTriggered?.Invoke(true);
    }

    /// <summary>
    /// Clears and resets all active confetti.
    /// </summary>
    public void ClearConfetti()
    {
        IsConfettiActive = false;
        ConfettiCount = 0;

        if (_confettiParticleSystem != null)
        {
            _confettiParticleSystem.Stop(true, ParticleSystemStopBehavior.StopEmittingAndClear);
        }

        OnConfettiTriggered?.Invoke(false);
    }

    private IEnumerator ConfettiAutoCleanup(float delaySeconds)
    {
        yield return new WaitForSeconds(delaySeconds);
        ClearConfetti();
    }

    private void EnsureConfettiParticleSystem()
    {
        if (_confettiParticleSystem != null) return;

        _confettiRoot = new GameObject("VictoryConfettiRoot");
        _confettiRoot.transform.SetParent(transform, false);
        _confettiRoot.transform.localPosition = new Vector3(0f, 6.0f, 0f);

        _confettiParticleSystem = _confettiRoot.AddComponent<ParticleSystem>();
        var main = _confettiParticleSystem.main;
        main.loop = false;
        main.startLifetime = 4.0f;
        main.startSpeed = 8.5f;
        main.startSize = 0.12f;
        main.maxParticles = 800;
        main.gravityModifier = 0.35f;
        main.simulationSpace = ParticleSystemSimulationSpace.World;

        // Multicolored celebratory confetti (gold, cyan, magenta, white)
        var grad = new Gradient();
        grad.SetKeys(
            new GradientColorKey[] {
                new GradientColorKey(new Color(1f, 0.85f, 0.2f), 0.0f),
                new GradientColorKey(new Color(0.15f, 0.85f, 1f), 0.35f),
                new GradientColorKey(new Color(1f, 0.2f, 0.65f), 0.70f),
                new GradientColorKey(Color.white, 1.0f)
            },
            new GradientAlphaKey[] { new GradientAlphaKey(1f, 0f), new GradientAlphaKey(1f, 0.8f), new GradientAlphaKey(0f, 1f) }
        );
        main.startColor = new ParticleSystem.MinMaxGradient(grad);

        var shape = _confettiParticleSystem.shape;
        shape.shapeType = ParticleSystemShapeType.Box;
        shape.scale = new Vector3(14f, 1f, 18f);

        var vel = _confettiParticleSystem.velocityOverLifetime;
        vel.enabled = true;
        vel.x = new ParticleSystem.MinMaxCurve(-2f, 2f);
        vel.z = new ParticleSystem.MinMaxCurve(-2f, 2f);

        var rot = _confettiParticleSystem.rotationOverLifetime;
        rot.enabled = true;
        rot.x = 240f;
        rot.y = 180f;

        var rend = _confettiParticleSystem.GetComponent<ParticleSystemRenderer>();
        rend.renderMode = ParticleSystemRenderMode.Billboard;
    }

    // ── Dynamic Stadium Lighting Presets (Day / Dusk / Night) ─────────────────
    /// <summary>
    /// Applies calibrated physical lighting preset to stadium scene.
    /// Day: bright daylight, high sun, soft daytime shadows.
    /// Dusk: golden hour ambient, low amber directional sun, early floodlights.
    /// Night: dark blue moonlight, 100% cyber/broadcast floodlights and volumetric shafts.
    /// </summary>
    public void ApplyLightingPreset(StadiumLightingPreset preset)
    {
        CurrentLighting = preset;
        LightingPresetData data = GetPresetData(preset);

        // 1. Ambient lighting
        RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Trilight;
        RenderSettings.ambientSkyColor = data.skyColor * data.ambientIntensity;
        RenderSettings.ambientEquatorColor = data.horizonColor * data.ambientIntensity;
        RenderSettings.ambientGroundColor = data.groundColor * data.ambientIntensity;
        RenderSettings.ambientIntensity = data.ambientIntensity;

        // 2. Atmospheric Fog
        RenderSettings.fog = true;
        RenderSettings.fogMode = FogMode.Exponential;
        RenderSettings.fogColor = data.fogColor;
        RenderSettings.fogDensity = data.fogDensity;

        // 3. Directional Sun
        Light sun = RenderSettings.sun;
        if (sun == null)
        {
            var lights = FindObjectsByType<Light>(FindObjectsInactive.Exclude);
            for (int i = 0; i < lights.Length; i++)
            {
                if (lights[i].type == LightType.Directional)
                {
                    sun = lights[i];
                    break;
                }
            }
        }

        if (sun != null)
        {
            sun.color = data.directionalLightColor;
            sun.intensity = data.directionalIntensity;
            sun.transform.rotation = Quaternion.Euler(data.directionalRotation);
        }

        // 4. Hook into StadiumLightingDirector spotlights if present
        if (StadiumLightingDirector.Instance != null)
        {
            StadiumLightingDirector.Instance.shadowsEnabled = true;
            StadiumLightingDirector.Instance.targetFogDensity = data.fogDensity;
            StadiumLightingDirector.Instance.volumetricFogColor = data.fogColor;
        }

        OnLightingChanged?.Invoke(CurrentLighting);
    }

    /// <summary>
    /// Returns calibrated lighting data for headless inspection or testing.
    /// </summary>
    public static LightingPresetData GetPresetData(StadiumLightingPreset preset)
    {
        return preset switch
        {
            StadiumLightingPreset.Day => new LightingPresetData
            {
                skyColor = new Color(0.55f, 0.75f, 0.98f),
                horizonColor = new Color(0.85f, 0.92f, 0.98f),
                groundColor = new Color(0.25f, 0.35f, 0.25f),
                ambientIntensity = 1.15f,
                directionalLightColor = new Color(1.0f, 0.97f, 0.92f),
                directionalIntensity = 1.30f,
                directionalRotation = new Vector3(50f, -30f, 0f),
                fogColor = new Color(0.75f, 0.85f, 0.95f),
                fogDensity = 0.002f,
                floodlightIntensity = 0.0f,
                floodlightsActive = false,
                displayName = "Jasný Den"
            },
            StadiumLightingPreset.Dusk => new LightingPresetData
            {
                skyColor = new Color(0.42f, 0.28f, 0.55f),
                horizonColor = new Color(0.96f, 0.52f, 0.22f),
                groundColor = new Color(0.18f, 0.14f, 0.12f),
                ambientIntensity = 0.90f,
                directionalLightColor = new Color(1.0f, 0.62f, 0.28f),
                directionalIntensity = 0.85f,
                directionalRotation = new Vector3(18f, -45f, 0f),
                fogColor = new Color(0.88f, 0.45f, 0.25f),
                fogDensity = 0.008f,
                floodlightIntensity = 0.45f,
                floodlightsActive = true,
                displayName = "Zlatý Soumrak"
            },
            StadiumLightingPreset.Night => new LightingPresetData
            {
                skyColor = new Color(0.04f, 0.06f, 0.12f),
                horizonColor = new Color(0.08f, 0.12f, 0.22f),
                groundColor = new Color(0.02f, 0.03f, 0.05f),
                ambientIntensity = 0.45f,
                directionalLightColor = new Color(0.22f, 0.32f, 0.55f),
                directionalIntensity = 0.18f,
                directionalRotation = new Vector3(65f, -20f, 0f),
                fogColor = new Color(0.06f, 0.10f, 0.18f),
                fogDensity = 0.015f,
                floodlightIntensity = 1.0f,
                floodlightsActive = true,
                displayName = "Noční Mítink"
            },
            _ => GetPresetData(StadiumLightingPreset.Day)
        };
    }
}
