using System;
using System.Collections.Generic;
using System.Text;
using UnityEngine;

/// <summary>
/// Data payload for athlete intro and presentation lower-third graphic.
/// </summary>
[Serializable]
public struct LowerThirdData
{
    public string athleteName;
    public string countryCode;
    public string disciplineName;
    public float personalBest;
    public float seasonBest;
    public int worldRank;
    public string ghostDeltaLabel;
    public bool isGhostDuelActive;
}

/// <summary>
/// Single finisher row on the official TV broadcast scoreboard.
/// </summary>
[Serializable]
public struct ScoreboardRow
{
    public int place;
    public string athleteName;
    public string countryCode;
    public float officialTime;
    public float deltaToLeader;
    public string badge; // "WR", "PB", "SB", "NR", "GOLD"
    public bool isPlayer;
}

/// <summary>
/// Complete official race results scoreboard payload.
/// </summary>
[Serializable]
public struct ScoreboardData
{
    public string disciplineName;
    public string meetTitle;
    public float windMps;
    public bool isPhotoFinish;
    public float photoFinishMarginSeconds;
    public List<ScoreboardRow> rows;
}

/// <summary>
/// High-fidelity TV broadcast graphic overlay system.
/// 
/// Manages:
/// 1. Spodní lišta (Athlete Lower-Third intro bar with PB, rank, and ghost delta).
/// 2. Časomíra (Live running stopwatch with reaction time and wind reading).
/// 3. Výsledková tabule (Official results scoreboard with medals, deltas, and photo finish review).
/// 4. Headless-compatible formatting and AdaptiveQualityScaler refresh throttling.
/// </summary>
public sealed class BroadcastOverlay : MonoBehaviour
{
    public static BroadcastOverlay Instance { get; private set; }

    // ── Graphic States ─────────────────────────────────────────────────────────
    public bool IsLowerThirdVisible { get; private set; } = false;
    public bool IsLiveTimerVisible { get; private set; } = false;
    public bool IsScoreboardVisible { get; private set; } = false;

    public LowerThirdData CurrentLowerThird { get; private set; }
    public ScoreboardData CurrentScoreboard { get; private set; }

    public float CurrentElapsedRaceTime { get; private set; } = 0.0f;
    public float CurrentWindMps { get; private set; } = 0.0f;
    public float CurrentReactionTime { get; private set; } = 0.0f;
    public float CurrentGhostTimeDelta { get; private set; } = 0.0f;

    // Quality throttled update tracking
    private float _lastUiUpdateTime = 0f;

    // Events
    public event Action<LowerThirdData> OnLowerThirdShown;
    public event Action OnLowerThirdHidden;
    public event Action<float, float> OnLiveTimerUpdated; // elapsed, ghostDelta
    public event Action<ScoreboardData> OnScoreboardShown;
    public event Action OnScoreboardHidden;

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(gameObject);
            return;
        }

        Instance = this;
        DontDestroyOnLoad(gameObject);
    }

    private void OnDestroy()
    {
        if (Instance == this)
        {
            Instance = null;
        }
    }

    // ── Spodní Lišta (Lower Third) ─────────────────────────────────────────────
    /// <summary>
    /// Displays the athlete introduction lower-third graphic.
    /// </summary>
    public void ShowAthleteLowerThird(
        string athleteName,
        string countryCode,
        string disciplineName,
        float pb,
        float sb,
        int rank,
        bool isGhostActive = false,
        float ghostDelta = 0f)
    {
        CurrentLowerThird = new LowerThirdData
        {
            athleteName = (athleteName ?? "Athlete").ToUpperInvariant(),
            countryCode = (countryCode ?? "CZE").ToUpperInvariant(),
            disciplineName = (disciplineName ?? "100m Sprint").ToUpperInvariant(),
            personalBest = pb,
            seasonBest = sb,
            worldRank = rank,
            isGhostDuelActive = isGhostActive,
            ghostDeltaLabel = isGhostActive ? FormatGhostDelta(ghostDelta) : string.Empty
        };

        IsLowerThirdVisible = true;
        OnLowerThirdShown?.Invoke(CurrentLowerThird);
    }

    public void HideLowerThird()
    {
        if (!IsLowerThirdVisible) return;
        IsLowerThirdVisible = false;
        OnLowerThirdHidden?.Invoke();
    }

    // ── Časomíra (Live Timer HUD) ──────────────────────────────────────────────
    public void StartLiveTimer(float windMps, float reactionTime)
    {
        IsLiveTimerVisible = true;
        CurrentElapsedRaceTime = 0.0f;
        CurrentWindMps = windMps;
        CurrentReactionTime = reactionTime;
        CurrentGhostTimeDelta = 0.0f;
        _lastUiUpdateTime = 0f;
    }

    public void UpdateLiveTimer(float elapsedSeconds, float ghostDelta, QualityTier tier = QualityTier.Balanced)
    {
        if (!IsLiveTimerVisible) return;

        // Adaptive Quality optimization: throttle UI redraw rate on BatterySaver tier
        float minInterval = GetRefreshIntervalForTier(tier);
        if (Time.time - _lastUiUpdateTime < minInterval)
        {
            return;
        }

        _lastUiUpdateTime = Time.time;
        CurrentElapsedRaceTime = elapsedSeconds;
        CurrentGhostTimeDelta = ghostDelta;

        OnLiveTimerUpdated?.Invoke(elapsedSeconds, ghostDelta);
    }

    public void StopLiveTimer()
    {
        IsLiveTimerVisible = false;
    }

    // ── Výsledková Tabule (Results Scoreboard) ─────────────────────────────────
    /// <summary>
    /// Displays the official post-race TV results scoreboard.
    /// </summary>
    public void ShowScoreboard(
        string disciplineName,
        string meetTitle,
        float windMps,
        List<ScoreboardRow> results,
        bool isPhotoFinish = false,
        float photoFinishMarginSeconds = 0f)
    {
        CurrentScoreboard = new ScoreboardData
        {
            disciplineName = (disciplineName ?? "100m Sprint").ToUpperInvariant(),
            meetTitle = (meetTitle ?? "World Athletics Meet").ToUpperInvariant(),
            windMps = windMps,
            rows = results ?? new List<ScoreboardRow>(),
            isPhotoFinish = isPhotoFinish,
            photoFinishMarginSeconds = photoFinishMarginSeconds
        };

        IsScoreboardVisible = true;
        IsLiveTimerVisible = false;
        OnScoreboardShown?.Invoke(CurrentScoreboard);
    }

    public void HideScoreboard()
    {
        if (!IsScoreboardVisible) return;
        IsScoreboardVisible = false;
        OnScoreboardHidden?.Invoke();
    }

    // ── Formatting Utilities (Pure / Deterministic) ────────────────────────────
    /// <summary>
    /// Formats elapsed seconds to professional TV broadcast timer format (e.g. 09.58 or 01:42.15).
    /// </summary>
    public static string FormatTimerText(float totalSeconds)
    {
        if (totalSeconds < 0f) totalSeconds = 0f;

        int minutes = (int)(totalSeconds / 60f);
        float seconds = totalSeconds % 60f;

        if (minutes > 0)
        {
            return $"{minutes:D2}:{seconds:00.00}";
        }
        else
        {
            return $"{seconds:00.00}";
        }
    }

    /// <summary>
    /// Formats ghost comparison delta (e.g. "-0.15s" when ahead, "+0.22s" when behind).
    /// </summary>
    public static string FormatGhostDelta(float deltaSeconds)
    {
        if (Mathf.Abs(deltaSeconds) < 0.005f)
        {
            return "TIED";
        }

        string sign = deltaSeconds < 0f ? "-" : "+";
        return $"{sign}{Mathf.Abs(deltaSeconds):F2}s";
    }

    /// <summary>
    /// Formats photo finish review badge (e.g. "PHOTO FINISH: Δ 0.012s (12 ms)").
    /// </summary>
    public static string FormatPhotoFinishReviewText(float marginSeconds)
    {
        if (marginSeconds <= 0.005f)
        {
            return "DEAD HEAT — NEROZHODNÝ DOBĚH (<0.01s)";
        }

        int ms = Mathf.RoundToInt(marginSeconds * 1000f);
        return $"FOTO FINIŠ: Δ {marginSeconds:F3}s ({ms} ms)";
    }

    /// <summary>
    /// Formats official wind reading with athletic compliance check (legal <= +2.0 m/s).
    /// </summary>
    public static string FormatWindReading(float windMps, out bool isLegal)
    {
        isLegal = windMps <= 2.0f;
        string sign = windMps >= 0f ? "+" : "";
        string status = isLegal ? "LEGAL" : "WIND-AIDED";
        return $"{sign}{windMps:F1} m/s ({status})";
    }

    /// <summary>
    /// Resolves update throttling rate according to current AdaptiveQualityScaler tier.
    /// </summary>
    public static float GetRefreshIntervalForTier(QualityTier tier)
    {
        return tier switch
        {
            QualityTier.BatterySaver => 0.08f, // ~12.5 Hz refresh to conserve battery
            QualityTier.Balanced => 0.033f,     // ~30 Hz refresh
            QualityTier.Ultra => 0.016f,        // ~60 Hz full precision refresh
            _ => 0.033f
        };
    }
}
