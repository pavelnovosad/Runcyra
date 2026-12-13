using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Fan engagement system — fans as a proper gameplay mechanic, not just a counter.
///
/// Tracks:
///   – Crowd favourite rating (how beloved the player is in home stadium)
///   – Fan expectations per race (based on form, rivals, tier)
///   – Post-race sentiment shift (exceeded/met/fell short)
///   – Home crowd advantage bonus when favourite status is high
///   – Fan milestone triggers (1k → 10k → 100k fans, unlock endorsements)
///   – Social momentum (viral moments from PBs/WRs amplify fan growth)
///
/// Integrates with:
///   – CrowdSimulator.SetPlayerIsFavourite()
///   – RaceAudioService tier-based crowd volume
///   – SponsorContractService (fans unlock higher-tier sponsors)
///   – CareerNarrativeService (fan milestone narrative moments)
/// </summary>
public static class FanEngagementService
{
    public enum FanSentiment
    {
        Ecstatic,    // exceeded all expectations
        Happy,       // met expectations
        Satisfied,   // close enough
        Disappointed,// fell short
        Angry,       // badly underperformed at high tier
    }

    public struct FanRaceExpectation
    {
        public float  expectedMinTime;    // slowest acceptable
        public float  expectedBestTime;   // fans want this
        public int    expectedPlace;      // what fans predict
        public string expectationLabel;   // "Win it", "Top 3", "Finish strong"
        public float  pressureMultiplier; // 0-1: psychological pressure on player
    }

    public struct FanMilestone
    {
        public int    fanCount;
        public string label;
        public string unlockDescription;
        public bool   triggersNarrative;
    }

    // ── Fan milestones ─────────────────────────────────────────────────────────
    private static readonly FanMilestone[] Milestones =
    {
        new FanMilestone { fanCount = 100,     label = "First Supporters",   unlockDescription = "Local sponsorship enquiries begin.",                     triggersNarrative = true  },
        new FanMilestone { fanCount = 1_000,   label = "Local Hero",         unlockDescription = "Regional media starts covering your races.",             triggersNarrative = true  },
        new FanMilestone { fanCount = 5_000,   label = "Rising Star",        unlockDescription = "National brand partnerships become available.",          triggersNarrative = true  },
        new FanMilestone { fanCount = 10_000,  label = "Fan Favourite",      unlockDescription = "Home crowd advantage activates. Crowd energy +15%.",     triggersNarrative = true  },
        new FanMilestone { fanCount = 50_000,  label = "National Icon",      unlockDescription = "Major sponsor deals unlocked. Media centre opens.",      triggersNarrative = true  },
        new FanMilestone { fanCount = 100_000, label = "World-Class Profile", unlockDescription = "Global brand deals. World championship entry unlocked.", triggersNarrative = true  },
        new FanMilestone { fanCount = 500_000, label = "Legend Status",      unlockDescription = "Diamond League invitation. Legacy challenge unlocked.",   triggersNarrative = true  },
    };

    // ── Build fan expectation for an upcoming race ─────────────────────────────
    public static FanRaceExpectation BuildExpectation(WorldGameState state, string meetTier)
    {
        string eventName = state?.focusEvent ?? "100m";
        // GetEventWorldRecord expects "Men"/"Women"; state stores "male"/"female".
        string genderCode = string.Equals(state?.runnerGender, "female", StringComparison.OrdinalIgnoreCase)
                            ? "Women" : "Men";
        float  wr        = RaceResultRulesServiceV2.GetEventWorldRecord(eventName, genderCode);
        // Guard: float.MaxValue is returned for unknown events (not infinity); treat as unknown.
        if (float.IsInfinity(wr) || wr <= 0f || wr >= float.MaxValue - 1f) wr = 9.58f;

        // Field event detection (Long Jump / Triple Jump: higher value = better).
        string evN      = eventName.ToUpperInvariant();
        bool isField    = evN == "LJ" || evN == "LONG JUMP" || evN == "TJ" || evN == "TRIPLE JUMP";

        // Base expectation: near player's current form
        var   pbs       = state?.personalRecords;
        float playerPB  = GetPersonalBest(pbs, eventName);
        float formFactor= state != null ? state.form / 100f : 0.5f;

        // Expected result: near PB ± small form adjustment.
        // Track  (lower=better): bestTime slightly below PB (faster), minTime slightly above (slower).
        // Field  (higher=better): bestTime slightly above PB (farther), minTime slightly below (shorter).
        float bestTime, minTime;
        if (isField)
        {
            bestTime = playerPB > 0f ? playerPB * (1f + formFactor * 0.02f) : wr * 0.92f;
            minTime  = playerPB > 0f ? playerPB * 0.975f : wr * 0.88f;
        }
        else
        {
            bestTime = playerPB > 0f ? playerPB * (1f - formFactor * 0.02f) : wr * 1.08f;
            minTime  = playerPB > 0f ? playerPB * 1.025f : wr * 1.12f;
        }

        // Place expectation based on tier
        int expectedPlace = (meetTier ?? "local").ToLowerInvariant() switch
        {
            "local"       => state?.fans > 500 ? 1 : 2,
            "regional"    => state?.fans > 2000 ? 2 : 3,
            "national"    => 3,
            "continental" => 4,
            "world"       => 5,
            "diamond"     => 4,
            _             => 3,
        };

        // Favourite status elevates expectations
        bool isFavourite = IsCrowdFavourite(state);
        if (isFavourite) expectedPlace = Mathf.Max(1, expectedPlace - 1);

        // Pressure scales with fan count and tier
        float pressure = Mathf.Clamp01(
            Mathf.Log10(Mathf.Max(1, state?.fans ?? 0)) / 6f +   // 0 at 1 fan, 1 at 1M
            TierToFloat(meetTier) * 0.3f
        );

        string label = expectedPlace == 1 ? "Win it"
                     : expectedPlace <= 3  ? $"Top {expectedPlace}"
                     : "Finish strong";

        return new FanRaceExpectation
        {
            expectedMinTime    = minTime,
            expectedBestTime   = bestTime,
            expectedPlace      = expectedPlace,
            expectationLabel   = label,
            pressureMultiplier = pressure,
        };
    }

    // ── Post-race sentiment calculation ────────────────────────────────────────
    public static (FanSentiment sentiment, int fanDelta, string narrative)
        CalculatePostRaceSentiment(WorldGameState state, float raceTime, int place,
            bool personalBest, bool worldRecord, FanRaceExpectation expectation)
    {
        FanSentiment sentiment;
        int fanDelta;
        string narrative;

        // For field events (Long Jump / Triple Jump), higher raceTime = better performance.
        string focEv = state?.focusEvent ?? string.Empty;
        string focEvN = focEv.ToUpperInvariant();
        bool isField = focEvN == "LJ" || focEvN == "LONG JUMP" || focEvN == "TJ" || focEvN == "TRIPLE JUMP";

        // beatExpectedTime: track → faster than expected; field → farther than expected.
        bool beatExpectedTime  = isField ? raceTime > expectation.expectedBestTime : raceTime < expectation.expectedBestTime;
        // metMinTime: track → at least as fast as minimum; field → at least as far as minimum.
        bool metMinTime        = isField ? raceTime >= expectation.expectedMinTime : raceTime < expectation.expectedMinTime;
        bool metPlaceExpect    = place <= expectation.expectedPlace;

        if (worldRecord)
        {
            sentiment = FanSentiment.Ecstatic;
            fanDelta  = CalculateFanGain(state, 5.0f, "world_record");
            narrative = "WORLD RECORD! The stadium has erupted. Your name is in the history books and trending globally.";
        }
        else if (personalBest && beatExpectedTime && place == 1)
        {
            sentiment = FanSentiment.Ecstatic;
            fanDelta  = CalculateFanGain(state, 3.0f, "pb_win");
            narrative = $"PB and victory! Fans are chanting your name. This performance will be replayed for years.";
        }
        else if (personalBest && (beatExpectedTime || metPlaceExpect))
        {
            sentiment = FanSentiment.Happy;
            fanDelta  = CalculateFanGain(state, 2.0f, "pb");
            narrative = $"Personal best! The crowd roars its approval. You delivered when it mattered.";
        }
        else if (metPlaceExpect && metMinTime)
        {
            sentiment = FanSentiment.Satisfied;
            fanDelta  = CalculateFanGain(state, 1.0f, "expected");
            narrative = $"{OrdinalSuffix(place)} place — exactly what your supporters expected. Solid, but leave them hungry for more.";
        }
        else if (!metMinTime && place > expectation.expectedPlace + 2)
        {
            sentiment = state.fans > 5000 ? FanSentiment.Angry : FanSentiment.Disappointed;
            fanDelta  = -CalculateFanLoss(state);
            narrative = $"Below expectations. Fans are quiet. {(state.fans > 5000 ? "They remember the standard you set." : "Bounce back with a strong training week.")}";
        }
        else
        {
            sentiment = FanSentiment.Satisfied;
            fanDelta  = CalculateFanGain(state, 0.5f, "ok");
            narrative = "A solid effort. Your fans stay loyal, though they know you have more to give.";
        }

        return (sentiment, fanDelta, narrative);
    }

    // ── Home crowd advantage (race performance bonus) ─────────────────────────
    /// <summary>
    /// Returns a speed/reaction multiplier when the player races at their home stadium
    /// and has crowd favourite status. Peak: +2.5% at max favourite rating.
    /// </summary>
    public static float GetHomeCrowdAdvantage(WorldGameState state, bool isHomeStadium)
    {
        if (!isHomeStadium || !IsCrowdFavourite(state)) return 1.0f;

        float favouriteScore = GetFavouriteScore(state);
        return 1f + favouriteScore * 0.025f;
    }

    // ── Crowd favourite status ─────────────────────────────────────────────────
    public static bool IsCrowdFavourite(WorldGameState state)
        => state != null && state.fans >= 10_000;

    public static float GetFavouriteScore(WorldGameState state)
    {
        if (state == null) return 0f;
        return Mathf.Clamp01(Mathf.Log10(Mathf.Max(1, state.fans)) / 6f);
    }

    // ── Check for milestone triggers ──────────────────────────────────────────
    public static List<FanMilestone> CheckMilestones(int previousFans, int newFans)
    {
        var triggered = new List<FanMilestone>();
        foreach (var milestone in Milestones)
        {
            if (previousFans < milestone.fanCount && newFans >= milestone.fanCount)
                triggered.Add(milestone);
        }
        return triggered;
    }

    // ── Social momentum: viral events amplify fan growth ─────────────────────
    public static int CalculateViralMomentFans(WorldGameState state, string momentType)
    {
        float baseFans = state.fans > 0 ? Mathf.Log10(state.fans) * 500f : 200f;
        float mult = momentType switch
        {
            "world_record" => 20.0f,
            "pb_massive"   => 8.0f,   // PB by >1%
            "pb"           => 3.0f,
            "win_diamond"  => 12.0f,
            "upset_win"    => 6.0f,   // beat much higher-ranked rival
            "comeback"     => 5.0f,   // win after major injury
            _              => 1.0f,
        };
        return Mathf.RoundToInt(baseFans * mult);
    }

    // ── Fan description for UI ─────────────────────────────────────────────────
    public static string GetFanDescription(int fans) => fans switch
    {
        >= 500_000 => "LEGEND — your face is on billboards worldwide.",
        >= 100_000 => "Global star — brands call you, not the other way around.",
        >= 50_000  => "National icon — recognized at every track in the country.",
        >= 10_000  => "Crowd favourite — home meets give you a genuine edge.",
        >= 5_000   => "Rising profile — national media is starting to take notice.",
        >= 1_000   => "Local hero — recognized at regional competitions.",
        >= 100     => "Building a following — your results are being watched.",
        _          => "Unknown — your story is just beginning.",
    };

    public static string GetSentimentLabel(FanSentiment sentiment) => sentiment switch
    {
        FanSentiment.Ecstatic    => "ECSTATIC",
        FanSentiment.Happy       => "Delighted",
        FanSentiment.Satisfied   => "Satisfied",
        FanSentiment.Disappointed=> "Disappointed",
        FanSentiment.Angry       => "Frustrated",
        _                        => "Neutral",
    };

    // ── Helpers ────────────────────────────────────────────────────────────────
    private static int CalculateFanGain(WorldGameState state, float multiplier, string context)
    {
        float baseGain = state.fans < 1000 ? 50f
                       : state.fans < 10000 ? 200f
                       : Mathf.Sqrt(state.fans) * 3f;
        return Mathf.Max(1, Mathf.RoundToInt(baseGain * multiplier));
    }

    private static int CalculateFanLoss(WorldGameState state)
    {
        return Mathf.Max(0, Mathf.RoundToInt(state.fans * 0.03f));  // lose up to 3% of fans
    }

    private static float GetPersonalBest(List<WorldPersonalRecordEntry> pbs, string eventName)
    {
        if (pbs == null || string.IsNullOrEmpty(eventName)) return -1f;
        foreach (var pb in pbs)
        {
            if (pb.bestTime > 0 &&
                string.Equals(pb.eventName, eventName, System.StringComparison.OrdinalIgnoreCase))
                return pb.bestTime;
        }
        return -1f;
    }

    private static float TierToFloat(string tier) => tier?.ToLowerInvariant() switch
    {
        "local" => 0f, "regional" => 0.2f, "national" => 0.4f,
        "continental" => 0.6f, "world" => 0.8f, "diamond" => 1.0f, _ => 0f,
    };

    private static string OrdinalSuffix(int n) => (n % 100) switch
    {
        11 or 12 or 13 => $"{n}th",
        _ => (n % 10) switch { 1 => $"{n}st", 2 => $"{n}nd", 3 => $"{n}rd", _ => $"{n}th" }
    };
}
