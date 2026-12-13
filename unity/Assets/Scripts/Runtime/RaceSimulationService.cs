using UnityEngine;

public static class RaceSimulationService
{
    public static float EaseInOut(float t)
    {
        return t * t * (3f - 2f * t);
    }

    public static float EvaluatePaceCurve(float t, string strategy)
    {
        strategy ??= string.Empty;
        if (strategy.IndexOf("Aggressive", System.StringComparison.OrdinalIgnoreCase) >= 0)
        {
            return Mathf.SmoothStep(0f, 1f, Mathf.Clamp01(t * 1.1f));
        }
        if (strategy.IndexOf("Negative", System.StringComparison.OrdinalIgnoreCase) >= 0)
        {
            return Mathf.Pow(t, 1.35f);
        }
        if (strategy.IndexOf("Conservative", System.StringComparison.OrdinalIgnoreCase) >= 0)
        {
            return Mathf.Lerp(t * 0.82f, t, 0.55f);
        }

        return Mathf.SmoothStep(0f, 1f, t);
    }

    public static float ComputeConditionOffset(
        WorldGameState state,
        string weatherLabel,
        float windMetersPerSecond,
        float equipmentBonus
    )
    {
        state ??= new WorldGameState();
        var conditioning = (state.form * 0.55f + state.energy * 0.45f) / 100f;
        var strategyBias = 0f;
        var strategy = state.raceStrategy ?? string.Empty;
        if (strategy.IndexOf("Aggressive", System.StringComparison.OrdinalIgnoreCase) >= 0)
        {
            strategyBias = -0.12f;
        }
        else if (strategy.IndexOf("Conservative", System.StringComparison.OrdinalIgnoreCase) >= 0)
        {
            strategyBias = 0.14f;
        }

        var labBonus = Mathf.Clamp((state.labLevel - 1) * -0.045f, -0.30f, 0f);
        var sponsorPerformanceBonus = Mathf.Clamp(state.sponsorLevel * -0.035f, -0.12f, 0f);
        var weatherPenalty = weatherLabel == "rain" ? 0.24f : weatherLabel == "cold" ? 0.14f : weatherLabel == "hot" ? 0.18f : 0f;

        // Spikes weather resistance mitigation
        float weatherMitigation = 0f;
        if (state.inventory != null)
        {
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    string id = entry.itemId.Substring("item_equipped_".Length);
                    if (id == "spikes_frost")
                    {
                        if (weatherLabel == "rain" || weatherLabel == "cold")
                            weatherMitigation += 0.10f;
                    }
                    else if (id == "spikes_solar")
                    {
                        if (weatherLabel == "hot")
                            weatherMitigation += 0.10f;
                    }
                    else if (id == "spikes_void")
                    {
                        weatherMitigation += 0.05f;
                    }
                    else if (id == "spikes_emerald")
                    {
                        if (weatherLabel == "rain" || weatherLabel == "cold")
                            weatherMitigation += 0.08f;
                    }
                }
            }
        }
        weatherPenalty = Mathf.Max(0f, weatherPenalty - weatherMitigation);

        var windBonus = Mathf.Clamp(windMetersPerSecond * -0.055f, -0.18f, 0.22f);

        // XP-based stat levels feed into performance so training has meaningful impact.
        // Weights are event-specific so that training in the right discipline matters:
        //   Sprint/hurdle : Speed 40%, Technique 25%, Endurance 20%, Strength 15%.
        //   800m/1500m    : Endurance 45%, Technique 25%, Speed 20%, Strength 10%.
        //   LJ/TJ (jumps) : Speed 35%, Strength 30%, Technique 25%, Endurance 10%.
        // At max level (100) in all weighted stats → −0.40s bonus regardless of discipline.
        float maxLv       = Mathf.Max(1f, AthleteXPService.MaxStatLevel);
        float speedLv     = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed);
        float enduranceLv = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance);
        float strengthLv  = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength);
        float techniqueLv = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique);

        float wSpeed, wEndurance, wStrength, wTechnique;
        string focN = (state.focusEvent ?? "100m").ToUpperInvariant();
        if (focN == "800M" || focN == "1500M")
        {
            // Middle distance: endurance-dominant stat profile.
            wEndurance = 0.45f; wTechnique = 0.25f; wSpeed = 0.20f; wStrength = 0.10f;
        }
        else if (focN == "LJ" || focN == "LONG JUMP" || focN == "TJ" || focN == "TRIPLE JUMP")
        {
            // Field events: power-speed hybrid — strength matters as much as top speed.
            wSpeed = 0.35f; wStrength = 0.30f; wTechnique = 0.25f; wEndurance = 0.10f;
        }
        else
        {
            // Sprint / hurdle / default: speed-focused.
            wSpeed = 0.40f; wTechnique = 0.25f; wEndurance = 0.20f; wStrength = 0.15f;
        }

        float avgStatFrac = (speedLv * wSpeed + techniqueLv * wTechnique + enduranceLv * wEndurance + strengthLv * wStrength) / maxLv;
        float statBonus   = Mathf.Lerp(0f, -0.40f, avgStatFrac);

        return Mathf.Lerp(0.75f, -0.55f, conditioning) + strategyBias + labBonus + equipmentBonus + sponsorPerformanceBonus + weatherPenalty + windBonus + statBonus;
    }

    public static float ComputeInstantSpeed(float progress, float tapMultiplier, float fatigueMultiplier, float displayDistance, float runDurationSeconds)
    {
        var baseline = displayDistance / Mathf.Max(1f, runDurationSeconds);
        var acceleration = Mathf.Lerp(0.72f, 1.12f, Mathf.SmoothStep(0f, 1f, Mathf.Clamp01(progress * 3.2f)));
        return baseline * acceleration * tapMultiplier * fatigueMultiplier;
    }

    public static bool IsWindLegalForRecord(float windMetersPerSecond, float displayDistance, bool isHurdleEvent)
    {
        if (windMetersPerSecond <= 2.0f)
        {
            return true;
        }

        // Per World Athletics rules, wind only affects records for events at or under 200m
        // (100m, 200m, 100mH, 110mH, LJ, TJ).
        // 300m hurdles and 400m hurdles (displayDistance >= 300m) are NOT wind-sensitive —
        // so over 200m is always legal regardless of whether it is a hurdle event.
        return displayDistance > 200f;
    }

    /// <summary>
    /// Calculates the athlete's finishing place among opponents.
    ///
    /// For track events:   lower finishTime is better → opponent beats player when opponentTime &lt; finishTime.
    /// For field events:   higher finishTime (distance) is better → opponent beats player when opponentTime &gt; finishTime.
    ///
    /// <paramref name="isFieldEvent"/> must be true for Long Jump and Triple Jump so that
    /// the comparison direction is correct (crowd feedback, HUD rank, etc.).
    /// </summary>
    /// <summary>
    /// Where the player lies while the race is still being run: one plus the
    /// number of rivals further down the track.
    ///
    /// The place shown during a race used to compare the seconds elapsed so far
    /// against each rival's projected finishing time, so the player led every
    /// race until the clock passed someone's estimate — regardless of who was
    /// actually in front. This reads the same distances the athletes are drawn
    /// at, which is the only version the crowd noise and the HUD can share with
    /// what the player can see.
    /// </summary>
    public static int CalculateLivePlace(
        float playerDistance,
        System.Collections.Generic.IReadOnlyList<float> opponentDistances,
        System.Collections.Generic.IReadOnlyList<bool>  countsForPlace)
    {
        if (opponentDistances == null) return 1;

        var place = 1;
        for (var i = 0; i < opponentDistances.Count; i++)
        {
            if (countsForPlace != null && i < countsForPlace.Count && !countsForPlace[i]) continue;
            if (opponentDistances[i] > playerDistance) place++;
        }
        return place;
    }

    public static int CalculateRacePlace(
        float finishTime,
        float runDurationSeconds,
        System.Collections.Generic.IReadOnlyList<float> opponentDurations,
        System.Collections.Generic.IReadOnlyList<bool>  countsForPlace,
        bool isFieldEvent = false)
    {
        var place = 1;
        for (var i = 0; i < opponentDurations.Count; i++)
        {
            if (i < countsForPlace.Count && !countsForPlace[i]) continue;

            var opponentMark = runDurationSeconds * Mathf.Max(0.7f, opponentDurations[i]);

            // Field events: higher mark = better; Track: lower time = better.
            bool opponentAhead = isFieldEvent
                ? opponentMark > finishTime    // opponent jumped farther
                : opponentMark < finishTime;   // opponent finished faster
            if (opponentAhead) place++;
        }

        return place;
    }

    /// <summary>
    /// Builds a post-race coach tip based on performance data.
    /// <para>
    /// For field events (<paramref name="isFieldEvent"/>=true), <paramref name="finishTime"/>
    /// is the jump distance in metres (higher = better) and <paramref name="baseRunDurationSeconds"/>
    /// is the expected best distance used as a quality threshold.
    /// </para>
    /// </summary>
    public static string BuildCoachTip(float reactionTime, float tapQuality, string weatherLabel,
        float windMetersPerSecond, float finishTime, float baseRunDurationSeconds,
        bool isFieldEvent = false, bool isMiddleDistance = false)
    {
        if (isFieldEvent)
        {
            // Field event (Long Jump / Triple Jump) specific coaching
            if (tapQuality < 0.50f)
                return "Approach rhythm needs work — aim for 175 BPM consistency into the board.";
            if (windMetersPerSecond > 1.8f)
                return "Good tailwind assist today. Nail the board on the next attempt.";
            if (windMetersPerSecond < -1.2f)
                return "Fighting the headwind — keep your centre of mass forward through take-off.";
            if (weatherLabel == "rain")
                return "Wet runway: plant your penultimate stride wider for board stability.";
            if (finishTime >= baseRunDurationSeconds)
                return "Big jump! Drive the free leg high on take-off to convert speed into height.";
            return "Shorten the step-count in your final three strides — board precision wins distance.";
        }

        if (isMiddleDistance)
        {
            // 800m / 1500m specific coaching — reaction and top speed are less critical
            if (tapQuality < 0.50f)
                return "Pacing rhythm was inconsistent. Focus on maintaining even lap splits.";
            if (weatherLabel == "rain")
                return "Rain race: stay tucked in the field and protect your rhythm.";
            if (windMetersPerSecond < -1.5f)
                return "Strong headwind — run in the shelter of the pack through the back straight.";
            if (finishTime <= baseRunDurationSeconds)
                return "Strong execution — your aerobic base is delivering. Build on it next week.";
            return "Good aerobic effort. Closing speed will come with VO2-max interval work.";
        }

        // Sprint / hurdle track event coaching
        if (reactionTime > 0.30f)
            return "Sharpen your reaction phase.";
        if (tapQuality < 0.55f)
            return "Find a smoother stride rhythm.";
        if (weatherLabel == "rain")
            return "Rain race: stay tall and patient.";
        if (windMetersPerSecond < -1.5f)
            return "Strong headwind: protect form late.";
        if (finishTime <= baseRunDurationSeconds)
            return "Excellent execution under pressure.";

        return "Good base. Chase a cleaner final phase.";
    }
}
