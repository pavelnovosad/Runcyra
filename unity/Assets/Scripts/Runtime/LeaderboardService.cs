using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Leaderboard service — local historical bests + online ranking submission.
///
/// Local leaderboard:
///   Per-event top-10 list stored in WorldGameState.raceHistoryV2.
///   Sorted by finish time ascending (lower = better for all timed events).
///   Persisted across sessions via save system.
///
/// Online ranking:
///   Submits results to Flutter bridge via FlutterBridgeController.
///   Flutter side posts to Supabase leaderboard table.
///   Unity reads back rank updates as JSON messages.
///
/// World Athletics reference times (men's elite benchmark):
///   100m: 9.58   200m: 19.19   400m: 43.03
///   800m: 1:40.91  1500m: 3:26.00  110H: 12.80  400H: 46.70
///
/// Women's elite benchmarks are stored separately in EliteTimeFemale and used
/// whenever isFemale=true is passed to EstimateNationalRank / EstimateWorldRank.
/// Without this, a female runner hitting the women's WR (e.g. 10.49s for 100m)
/// would receive national rank ~29 instead of rank 1.
///
/// Ranking points: use RaceResultRulesServiceV2.ComputeRankingPoints()
/// </summary>
public static class LeaderboardService
{
    public const int LocalTopN = 10;

    // ── Personal best update ──────────────────────────────────────────────────
    public struct PBUpdateResult
    {
        public bool   isNewPB;
        public float  improvement;    // seconds faster (positive = better)
        public float  previousBest;
        public float  newBest;
    }

    public static PBUpdateResult TryUpdatePersonalBest(WorldGameState state,
        string eventName, float finishTime, float reactionTime, float peakSpeed, int combo)
    {
        var entry = FindOrCreatePBEntry(state, eventName);
        string key = NormalizeEventKey(eventName);
        bool isField = key == "lj" || key == "tj";   // field events: higher = better

        // For unset PB: use a sentinel that any real result beats.
        float prev = entry.bestTime < 0f
            ? (isField ? finishTime - 1f : finishTime + 1f)
            : entry.bestTime;

        // Track: new time < prev time = improvement. Field: new distance > prev distance = improvement.
        bool improved = isField ? finishTime > prev : finishTime < prev;
        if (improved)
        {
            float old        = entry.bestTime < 0 ? finishTime : entry.bestTime;
            entry.bestTime   = finishTime;
            entry.peakSpeed  = Mathf.Max(entry.peakSpeed, peakSpeed);
            entry.bestCombo  = Mathf.Max(entry.bestCombo, combo);
            if (reactionTime > 0f && (entry.bestReaction < 0f || reactionTime < entry.bestReaction))
                entry.bestReaction = reactionTime;

            state.personalBestsSet++;
            float improvement = isField ? finishTime - old : old - finishTime;
            return new PBUpdateResult { isNewPB=true, improvement=improvement, previousBest=old, newBest=finishTime };
        }

        // Still update peak speed and combo even without PB
        entry.peakSpeed = Mathf.Max(entry.peakSpeed, peakSpeed);
        entry.bestCombo = Mathf.Max(entry.bestCombo, combo);
        return new PBUpdateResult { isNewPB=false, previousBest=prev, newBest=prev };
    }

    // ── Local race history ────────────────────────────────────────────────────
    /// <summary>Add to raceHistoryV2 and prune to LocalTopN per event.</summary>
    public static void RecordRaceResult(WorldGameState state, WorldRaceHistoryEntry entry)
    {
        state.raceHistoryV2.Add(entry);

        // Prune per event: keep best LocalTopN
        var byEvent = new List<WorldRaceHistoryEntry>();
        foreach (var r in state.raceHistoryV2)
            if (string.Equals(r.eventName, entry.eventName, System.StringComparison.OrdinalIgnoreCase)) byEvent.Add(r);

        if (byEvent.Count > LocalTopN)
        {
            string evKey = NormalizeEventKey(entry.eventName);
            bool isFieldEv = evKey == "lj" || evKey == "tj";
            // Track: sort ascending (fastest time first), prune worst (last).
            // Field: sort descending (longest distance first), prune worst (last).
            if (isFieldEv)
                byEvent.Sort((a, b) => b.finishTime.CompareTo(a.finishTime));  // longest first
            else
                byEvent.Sort((a, b) => a.finishTime.CompareTo(b.finishTime));  // fastest first
            var toRemove = byEvent[byEvent.Count - 1];
            state.raceHistoryV2.Remove(toRemove);
        }
    }

    /// <summary>Returns top-N results for an event, sorted best-first (fastest for track, longest for field).</summary>
    public static List<WorldRaceHistoryEntry> GetTopResults(WorldGameState state, string eventName, int n = LocalTopN)
    {
        var list = new List<WorldRaceHistoryEntry>();
        foreach (var r in state.raceHistoryV2)
            if (string.Equals(r.eventName, eventName, System.StringComparison.OrdinalIgnoreCase)) list.Add(r);
        string key = NormalizeEventKey(eventName);
        bool isField = key == "lj" || key == "tj";
        if (isField)
            list.Sort((a, b) => b.finishTime.CompareTo(a.finishTime));  // longest first
        else
            list.Sort((a, b) => a.finishTime.CompareTo(b.finishTime));  // fastest first
        if (list.Count > n) list.RemoveRange(n, list.Count - n);
        return list;
    }

    // ── National/world rank estimation ────────────────────────────────────────
    /// <summary>
    /// Estimates national rank from finish time using reference performance curves.
    /// Deterministic — calling with the same time always returns the same rank.
    /// 1 = world-class, 9999 = beginner.
    ///
    /// Uses a smooth power-curve mapping t01 → rank so small time improvements
    /// produce meaningful rank movement throughout the career.
    ///
    /// Pass <paramref name="isFemale"/> = true for female athletes so that women's
    /// WR benchmarks are used instead of men's for ALL events:
    ///   • 100m WR 10.49s → rank 1 (not rank ~29 vs men's 9.58s)
    ///   • 400m WR 47.60s → rank 1 (not rank ~50 vs men's 43.03s)
    ///   • LJ WR 7.52m    → rank 1 (not rank ~71st percentile vs 8.95m)
    /// 110m Hurdles is a men's event; if a female athlete selects it the
    /// men's reference is used as a fallback (no EliteTimeFemale entry for 110h).
    /// </summary>
    public static int EstimateNationalRank(string eventName, float finishTime, bool isFemale = false)
    {
        string key = NormalizeEventKey(eventName);

        float elite, beginner;

        // Women get ranked against women's reference curves for ALL events.
        // If no female entry exists (e.g. 110h — men's only event), fall through
        // to the men's reference which is an acceptable approximation.
        if (isFemale && EliteTimeFemale.TryGetValue(key, out float eliteF))
        {
            elite = eliteF;
            beginner = BeginnerTimeFemale.TryGetValue(key, out float beginF) ? beginF : finishTime * 1.30f;
        }
        else
        {
            if (!EliteTime.TryGetValue(key, out elite))
                elite = finishTime * 0.92f;
            if (!BeginnerTime.TryGetValue(key, out beginner))
                beginner = finishTime + 30f;
        }

        float t01 = Mathf.Clamp01(Mathf.InverseLerp(beginner, elite, finishTime));

        // Power curve: rank = 9999 * (1 - t01)^3  → 0% → 9999, 100% → 0
        // Clamp minimum to 1 (can't exceed world No.1 by formula alone).
        int rank = Mathf.RoundToInt(9999f * Mathf.Pow(1f - t01, 3f));
        return Mathf.Clamp(rank, 1, 9999);
    }

    public static int EstimateWorldRank(string eventName, float finishTime, bool isFemale = false)
    {
        int nat = EstimateNationalRank(eventName, finishTime, isFemale);
        // World rank ≈ 10–20× national rank, capped at 99 999.
        return Mathf.Clamp(nat * 15, nat, 99_999);
    }

    // ── Online ranking submission ──────────────────────────────────────────────
    /// <summary>Submits result to Flutter bridge for Supabase upload.</summary>
    public static void SubmitOnlineResult(WorldGameState state, string eventName,
        float finishTime, bool windLegal, float wind, int place, string meetTier,
        bool isPB = false, float reactionTime = 0f)
    {
        if (!windLegal) return; // wind-aided times excluded from online rankings

        string evN    = eventName.ToUpperInvariant();
        bool isField  = evN == "LJ" || evN == "LONG JUMP" || evN == "TJ" || evN == "TRIPLE JUMP";
        var payload = new RunCyra.Bridge.FlutterBridgeController.RaceFinishData
        {
            discipline    = eventName,
            finishTime    = finishTime,
            place         = place,
            windSpeed     = wind,
            isPB          = isPB,
            isWR          = false,
            reactionTime  = reactionTime,
            rankingPoints = RaceResultRulesServiceV2.ComputeRankingPoints(place, meetTier, isPB, windLegal),
            isFieldEvent  = isField,
        };
        RunCyra.Bridge.FlutterBridgeController.SendRaceFinish(payload);
    }

    // ── World Athletics reference times (men) ────────────────────────────────
    private static readonly Dictionary<string, float> EliteTime = new()
    {
        { "100m",  9.58f  }, { "200m",  19.19f }, { "300m",  31.50f },
        { "400m",  43.03f }, { "800m",  100.91f},  // 1:40.91
        { "1500m", 206.00f},  // 3:26.00
        { "110h",  12.80f }, { "100h",  12.12f },
        { "300h",  34.48f },  // 300m hurdles (non-WA standard; best known men's mark)
        { "400h",  46.70f },  // 45.94 Warholm — slightly softened for curve fit
        { "60m",   6.34f  },
        { "lj",    8.95f  },  // 8.95m (higher is better)
        { "tj",    18.29f },  // 18.29m Jonathan Edwards, 1995 (higher is better)
    };

    private static readonly Dictionary<string, float> BeginnerTime = new()
    {
        { "100m",  16.0f  }, { "200m",  34.0f  }, { "300m",  52.0f  },
        { "400m",  80.0f  }, { "800m",  240.0f }, { "1500m", 600.0f  },
        { "110h",  22.0f  }, { "100h",  21.0f  },
        { "300h",  58.0f  },  // beginner 300m hurdles baseline
        { "400h",  75.0f  },
        { "60m",   9.0f   },
        { "lj",    4.0f   },
        { "tj",    9.0f   },  // beginner triple jump baseline
    };

    // ── Women's reference marks (all events) ─────────────────────────────────
    // Used when isFemale=true so female athletes are ranked on women's curves.
    //
    // Track WRs (World Athletics, as of 2025):
    //   60m  : 6.92s  Irina Privalova (1993)
    //   100m : 10.49s Florence Griffith-Joyner (1988)
    //   200m : 21.34s Florence Griffith-Joyner (1988)
    //   300m : 35.30s Ana Guevara (2003)
    //   400m : 47.60s Marita Koch (1985)
    //   800m : 113.28s (1:53.28) Jarmila Kratochvílová (1983)
    //   1500m: 230.07s (3:50.07) Faith Kipyegon (2023)
    //   100h : 12.12s  Kendra Harrison (2016)
    //   300h : 38.16s  (women's non-standard best known mark)
    //   400h : 50.65s  Sydney McLaughlin-Levrone (2023)
    //   (110h is a men's event; women do not race it)
    // Field WRs:
    //   LJ   : 7.52m  Galina Chistyakova (1988)
    //   TJ   : 15.67m Inessa Kravets (1995)
    private static readonly Dictionary<string, float> EliteTimeFemale = new()
    {
        // Track
        { "60m",    6.92f  },
        { "100m",  10.49f  },
        { "200m",  21.34f  },
        { "300m",  35.30f  },  // Ana Guevara (2003)
        { "400m",  47.60f  },
        { "800m",  113.28f },  // 1:53.28
        { "1500m", 230.07f },  // 3:50.07
        { "100h",  12.12f  },  // women's only event — same as EliteTime
        { "300h",  38.16f  },  // women's 300m hurdles non-standard best
        { "400h",  50.65f  },  // Sydney McLaughlin-Levrone (2023)
        // Field (higher is better)
        { "lj",     7.52f  },
        { "tj",    15.67f  },
    };

    private static readonly Dictionary<string, float> BeginnerTimeFemale = new()
    {
        // Track — roughly 12–15 % slower than men's beginner baselines
        { "60m",    12.0f  },
        { "100m",   18.5f  },
        { "200m",   40.0f  },
        { "300m",   62.0f  },
        { "400m",   88.0f  },
        { "800m",  290.0f  },  // ~4:50
        { "1500m", 700.0f  },  // ~11:40
        { "100h",  23.0f   },
        { "300h",  65.0f   },  // beginner women's 300m hurdles
        { "400h",  85.0f   },
        // Field — lower beginner distances for women
        { "lj",     3.50f  },
        { "tj",     7.50f  },
    };

    /// <summary>
    /// Normalises a canonical event name (e.g. "110m Hurdles", "Long Jump")
    /// to the abbreviated lookup key used in EliteTime / BeginnerTime.
    /// </summary>
    private static string NormalizeEventKey(string eventName)
    {
        if (string.IsNullOrEmpty(eventName)) return "";
        return eventName.ToLowerInvariant().Trim() switch
        {
            "110m hurdles" or "110h" => "110h",
            "100m hurdles" or "100h" => "100h",
            "300m hurdles" or "300h" => "300h",   // own reference curve (was approximated as 400h)
            "400m hurdles" or "400h" => "400h",
            "long jump"    or "lj"   => "lj",
            "triple jump"  or "tj"   => "tj",
            var k                    => k,
        };
    }

    // ── Format helpers ────────────────────────────────────────────────────────
    public static string FormatTime(float seconds, string eventName)
    {
        // Middle-distance events display as m:ss.xx; field events show metres; others show seconds.
        string key = NormalizeEventKey(eventName);
        if (key == "lj" || key == "tj")
            return $"{seconds:F2}m";   // Long Jump / Triple Jump: show metres
        bool isLong = key == "800m" || key == "1500m" || seconds >= 60f;
        if (!isLong)
            return seconds.ToString("0.00");
        int min = (int)(seconds / 60f);
        float sec = seconds - min * 60f;
        return $"{min}:{sec:00.00}";
    }

    public static string FormatRank(int rank)
    {
        if (rank >= 9999) return "Unranked";
        return rank switch { 1 => "1st", 2 => "2nd", 3 => "3rd", _ => $"{rank}th" };
    }

    // ── Helpers ───────────────────────────────────────────────────────────────
    private static WorldPersonalRecordEntry FindOrCreatePBEntry(WorldGameState state, string eventName)
    {
        foreach (var e in state.personalRecords)
            if (string.Equals(e.eventName, eventName, System.StringComparison.OrdinalIgnoreCase)) return e;
        var entry = new WorldPersonalRecordEntry { eventName = eventName, bestTime = -1f, bestReaction = -1f };
        state.personalRecords.Add(entry);
        return entry;
    }
}
