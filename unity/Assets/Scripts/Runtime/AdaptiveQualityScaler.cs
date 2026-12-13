using System;
using UnityEngine;

public enum QualityTier
{
    BatterySaver = 0,
    Balanced = 1,
    Ultra = 2
}

/// <summary>
/// Monitors real-time FPS and frame-time over a 60-frame rolling window.
/// Automatically adjusts graphic quality tiers (Ultra -> Balanced -> Battery Saver)
/// when FPS falls below 55 FPS, and promotes tier when maintaining a stable 60 FPS for 30s.
/// Integrates with UnityPerformanceBootstrap.
/// </summary>
public sealed class AdaptiveQualityScaler : MonoBehaviour
{
    public const int WindowSize = 60;
    public const float DowngradeFpsThreshold = 55.0f;
    public const float UpgradeFpsThreshold = 59.0f;
    public const float UpgradeHoldDuration = 30.0f;
    public const float DowngradeCooldownDuration = 3.0f;

    public const string PrefKeyEnabled = "runcyra_adaptive_quality_enabled";

    public static AdaptiveQualityScaler Instance { get; private set; }

    public static bool IsEnabled
    {
        get => PlayerPrefs.GetInt(PrefKeyEnabled, 1) == 1;
        set
        {
            PlayerPrefs.SetInt(PrefKeyEnabled, value ? 1 : 0);
            PlayerPrefs.Save();
        }
    }

    // ── Rolling Buffer State ──────────────────────────────────────────────────
    private readonly float[] _frameTimes = new float[WindowSize];
    private int _bufferIndex = 0;
    private int _sampleCount = 0;
    private float _frameTimeSum = 0f;

    // ── Adaptation State ──────────────────────────────────────────────────────
    public static QualityTier ActiveTier => Instance != null ? Instance.CurrentTier : QualityTier.Balanced;
    public QualityTier CurrentTier { get; private set; } = QualityTier.Balanced;
    public float StableHoldTimer { get; set; } = 0f;
    public float DowngradeCooldownTimer { get; set; } = 0f;

    public event Action<QualityTier> OnTierChanged;

    // ── Weather & Particle Scaling Integration ──────────────────────────────
    public bool IsRainingActive { get; set; } = false;

    /// <summary>
    /// Gets the effective particle quality tier, automatically downgrading by one tier when rain is active
    /// to preserve GPU fillrate and frame stability.
    /// </summary>
    public static QualityTier GetParticleQualityTier(QualityTier baseTier, bool isRaining)
    {
        if (!isRaining) return baseTier;
        return baseTier switch
        {
            QualityTier.Ultra => QualityTier.Balanced,
            QualityTier.Balanced => QualityTier.BatterySaver,
            QualityTier.BatterySaver => QualityTier.BatterySaver,
            _ => QualityTier.BatterySaver
        };
    }

    public QualityTier EffectiveParticleTier => GetParticleQualityTier(CurrentTier, IsRainingActive);

    /// <summary>
    /// Returns the particle count multiplier according to quality tier and rain status.
    /// </summary>
    public static float GetParticleCountMultiplier(QualityTier tier, bool isRaining)
    {
        var effectiveTier = GetParticleQualityTier(tier, isRaining);
        return effectiveTier switch
        {
            QualityTier.Ultra => 1.0f,
            QualityTier.Balanced => 0.55f,
            QualityTier.BatterySaver => 0.25f,
            _ => 0.5f
        };
    }

    public float AverageFrameTimeSeconds => _sampleCount > 0 ? (_frameTimeSum / _sampleCount) : (1f / 60f);
    public float AverageFrameTimeMs => AverageFrameTimeSeconds * 1000f;
    public float AverageFps => AverageFrameTimeSeconds > 0.0001f ? (1f / AverageFrameTimeSeconds) : 60f;
    public int SampleCount => _sampleCount;

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    public static void AutoInstall()
    {
        if (Instance != null) return;
        var go = new GameObject("AdaptiveQualityScaler");
        DontDestroyOnLoad(go);
        Instance = go.AddComponent<AdaptiveQualityScaler>();
    }

    public static void EnsureInstalled(int initialPreset = 1)
    {
        if (Instance == null)
        {
            AutoInstall();
        }
        if (Instance != null)
        {
            Instance.SetInitialTier((QualityTier)Mathf.Clamp(initialPreset, 0, 2));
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
        ResetState(QualityTier.Balanced);
    }

    public void SetInitialTier(QualityTier tier)
    {
        CurrentTier = tier;
        StableHoldTimer = 0f;
        DowngradeCooldownTimer = 0f;
    }

    public void ResetState(QualityTier tier = QualityTier.Balanced)
    {
        Array.Clear(_frameTimes, 0, WindowSize);
        _bufferIndex = 0;
        _sampleCount = 0;
        _frameTimeSum = 0f;
        CurrentTier = tier;
        StableHoldTimer = 0f;
        DowngradeCooldownTimer = 0f;
    }

    private void Update()
    {
        if (!IsEnabled) return;

        float dt = Mathf.Clamp(Time.unscaledDeltaTime, 0.001f, 0.2f);
        RecordSample(dt);
        StepEvaluation(dt);
    }

    /// <summary>
    /// Records a frame delta time into the 60-frame rolling window.
    /// </summary>
    public void RecordSample(float frameTimeSeconds)
    {
        if (frameTimeSeconds <= 0f) frameTimeSeconds = 0.001f;

        if (_sampleCount >= WindowSize)
        {
            _frameTimeSum -= _frameTimes[_bufferIndex];
        }
        else
        {
            _sampleCount++;
        }

        _frameTimes[_bufferIndex] = frameTimeSeconds;
        _frameTimeSum += frameTimeSeconds;
        _bufferIndex = (_bufferIndex + 1) % WindowSize;
    }

    /// <summary>
    /// Evaluates the rolling average and triggers tier adjustments if thresholds are met.
    /// Returns true if tier was changed.
    /// </summary>
    public bool StepEvaluation(float dt)
    {
        if (!IsEnabled) return false;

        if (DowngradeCooldownTimer > 0f)
        {
            DowngradeCooldownTimer -= dt;
        }

        // Need at least 30 samples to make statistically sound decisions
        if (_sampleCount < 30)
        {
            return false;
        }

        float currentFps = AverageFps;

        // ── 1. Downgrade Check: below 55 FPS ─────────────────────────────────
        if (currentFps < DowngradeFpsThreshold && DowngradeCooldownTimer <= 0f)
        {
            if (CurrentTier > QualityTier.BatterySaver)
            {
                CurrentTier = (QualityTier)((int)CurrentTier - 1);
                StableHoldTimer = 0f;
                DowngradeCooldownTimer = DowngradeCooldownDuration;
                ApplyTier(CurrentTier);
                return true;
            }
        }

        // ── 2. Upgrade Check: stable 60 FPS for 30 seconds ───────────────────
        if (currentFps >= UpgradeFpsThreshold)
        {
            StableHoldTimer += dt;
            if (StableHoldTimer >= UpgradeHoldDuration)
            {
                if (CurrentTier < QualityTier.Ultra)
                {
                    CurrentTier = (QualityTier)((int)CurrentTier + 1);
                    StableHoldTimer = 0f;
                    ApplyTier(CurrentTier);
                    return true;
                }
            }
        }
        else
        {
            // Reset hold time if FPS drops below the stable threshold
            StableHoldTimer = 0f;
        }

        return false;
    }

    private void ApplyTier(QualityTier tier)
    {
        UnityPerformanceBootstrap.ApplyPreset((int)tier);

        // Sync with WorldGameStateStore if active
        try
        {
            var state = WorldGameStateStore.Load();
            if (state != null && state.qualityPreset != (int)tier)
            {
                state.qualityPreset = (int)tier;
                WorldGameStateStore.Save(state);
            }
        }
        catch { }

        OnTierChanged?.Invoke(tier);
    }

    /// <summary>
    /// Fills the rolling buffer with uniform samples without advancing evaluation timers.
    /// </summary>
    public void PrimeBuffer(float targetFps)
    {
        float frameDt = targetFps > 0f ? (1f / targetFps) : 0.01667f;
        for (int i = 0; i < WindowSize; i++)
        {
            RecordSample(frameDt);
        }
    }

    /// <summary>
    /// Deterministic simulation helper for unit testing.
    /// Feeds simulated frames and steps evaluation.
    /// </summary>
    public void SimulateFrames(int frameCount, float targetFps, float timeStep = -1f)
    {
        float frameDt = targetFps > 0f ? (1f / targetFps) : 0.01667f;
        float evalDt = timeStep > 0f ? timeStep : frameDt;

        for (int i = 0; i < frameCount; i++)
        {
            RecordSample(frameDt);
            StepEvaluation(evalDt);
        }
    }
}
