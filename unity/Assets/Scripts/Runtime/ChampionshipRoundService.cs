using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Models the <b>round-to-round fatigue and effort trade-off</b> of a championship sprint run over
/// Heats → Semifinals → Final. Qualification itself (who advances from a set of times) is handled
/// by <see cref="RaceResultRulesServiceV2.DetermineQualifiersFromHeats"/>; this service produces
/// the <i>times</i> an athlete posts given how hard they ran each round and how much fatigue they
/// carry.
///
/// <para>The emergent strategy mirrors real championships: cruise the early rounds at the minimum
/// effort that still qualifies to arrive fresh, because going all-out every round accumulates
/// fatigue that costs you in the final. Pure, deterministic logic → fully unit-testable.</para>
/// </summary>
public static class ChampionshipRoundService
{
    public enum Round { Heat, Semifinal, Final }

    // Each unit of carried fatigue adds this fraction to the round time.
    private const float FatiguePenaltyPerUnit = 0.04f;
    // Fatigue added by a round, before recovery (scaled by effort²).
    private const float RoundFatigueCost = 1.0f;

    public struct RoundAthlete
    {
        public float baseTime;          // fresh, full-effort time for the event (seconds)
        public float recoveryAbility01; // how quickly fatigue is shed between rounds
    }

    public struct RoundOutcome
    {
        public Round round;
        public float effort;          // 0.8 (cruise) .. 1.0 (all-out)
        public float fatigueBefore;
        public float time;            // posted time, slower with fatigue / lower effort
        public float fatigueAfter;    // fatigue immediately after the round (pre-recovery)
    }

    /// <summary>
    /// Posts a time for a single round given the chosen <paramref name="effort"/> (clamped to
    /// 0.8..1.0) and the fatigue carried in. Returns the time and the new fatigue level.
    /// </summary>
    public static RoundOutcome RunRound(RoundAthlete a, Round round, float effort, float fatigueBefore)
    {
        effort = Mathf.Clamp(effort, 0.8f, 1.0f);
        fatigueBefore = Mathf.Max(0f, fatigueBefore);

        float speedFactor = EffortSpeedFactor(effort);
        float time = a.baseTime * (1f + fatigueBefore * FatiguePenaltyPerUnit) / speedFactor;
        float fatigueAfter = fatigueBefore + effort * effort * RoundFatigueCost;

        return new RoundOutcome
        {
            round = round,
            effort = effort,
            fatigueBefore = fatigueBefore,
            time = time,
            fatigueAfter = fatigueAfter,
        };
    }

    /// <summary>
    /// Recovers fatigue between rounds. <paramref name="restFactor01"/> reflects the rest gap
    /// (1 = a full day between rounds, less = same-session turnaround).
    /// </summary>
    public static float Recover(RoundAthlete a, float fatigue, float restFactor01)
    {
        float ability = Mathf.Clamp01(a.recoveryAbility01);
        float rest = Mathf.Clamp01(restFactor01);
        float recoveryRate = Mathf.Lerp(0.25f, 0.55f, ability) * rest;
        return Mathf.Max(0f, fatigue * (1f - recoveryRate));
    }

    /// <summary>
    /// Runs a full progression. <paramref name="efforts"/> is one entry per round;
    /// <paramref name="restFactors"/> has one entry per gap between rounds (length = rounds − 1).
    /// </summary>
    public static List<RoundOutcome> SimulateProgression(RoundAthlete a, Round[] rounds,
                                                          float[] efforts, float[] restFactors)
    {
        var outcomes = new List<RoundOutcome>();
        if (rounds == null || efforts == null || rounds.Length == 0 || efforts.Length < rounds.Length)
        {
            return outcomes;
        }

        float fatigue = 0f;
        for (int i = 0; i < rounds.Length; i++)
        {
            var outcome = RunRound(a, rounds[i], efforts[i], fatigue);
            outcomes.Add(outcome);
            fatigue = outcome.fatigueAfter;

            // Recover before the next round (if any).
            if (i < rounds.Length - 1)
            {
                float rest = (restFactors != null && i < restFactors.Length) ? restFactors[i] : 1f;
                fatigue = Recover(a, fatigue, rest);
            }
        }

        return outcomes;
    }

    /// <summary>Effort 0.8 → 0.94× speed (easing down), 1.0 → full speed.</summary>
    private static float EffortSpeedFactor(float effort)
        => 0.94f + (effort - 0.8f) * 0.3f;
}
