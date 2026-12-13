using UnityEngine;

/// <summary>
/// Deterministic simulation of a 4×100 m relay, where the interesting skill is the three baton
/// <b>exchanges</b> rather than the running itself.
///
/// <para>Model:</para>
/// <list type="bullet">
///   <item>Leg 1 runs from a standing start (their flat 100 m ability).</item>
///   <item>Legs 2–4 receive the baton on the move, so they run with a <b>flying start</b> —
///   worth ~<see cref="FlyingStartBonus"/> s faster than a standing 100 m.</item>
///   <item>Each of the three exchanges has a player-driven <b>timing quality</b> (0..1). A crisp
///   pass carries the incoming runner's speed (small time gain); a mistimed one forces the
///   outgoing runner to check or wait (time loss). Below <see cref="DqQualityThreshold"/> the
///   pass leaves the 30 m changeover zone or the baton is dropped → <b>disqualification</b>.</item>
/// </list>
///
/// A well-drilled quartet therefore beats the naïve sum of four 100 m times — exactly why relay
/// splits look "impossible". Pure logic → identical for player and AI, fully unit-testable. The
/// gameplay layer just produces the four leg times and three exchange qualities.
/// </summary>
public static class RelayExchangeService
{
    public const float ChangeoverZoneMetres = 30f;   // current World Athletics takeover zone
    public const float FlyingStartBonus = 0.85f;     // seconds a running start saves over standing
    public const float ExchangeMaxGain = 0.05f;      // best-case extra gain from a perfect pass
    public const float ExchangeMaxLoss = 0.70f;      // worst-case loss from a botched (but legal) pass
    public const float DqQualityThreshold = 0.12f;   // below this → pass outside zone / dropped baton

    public struct RelayLeg
    {
        public string runnerName;
        public float flatHundredTime;   // the runner's standing 100 m ability, seconds
    }

    public struct RelayResult
    {
        public bool disqualified;
        public string dqReason;
        public float totalTime;             // team time, seconds (0 if DQ)
        public float[] legTimes;            // effective time contributed by each leg
        public float[] exchangeDeltas;      // time delta from each of the 3 exchanges (− = gain)
        public float timeSavedVsFlatSum;    // sum of flat 100 m times − team time (≈ flying-start value)
    }

    /// <summary>
    /// Simulates the relay. <paramref name="legs"/> must have 4 entries and
    /// <paramref name="exchangeQualities"/> 3 entries (each 0..1). An invalid lineup or any
    /// exchange below the DQ threshold returns a disqualified result.
    /// </summary>
    public static RelayResult Simulate(RelayLeg[] legs, float[] exchangeQualities)
    {
        if (legs == null || legs.Length != 4 || exchangeQualities == null || exchangeQualities.Length != 3)
        {
            return new RelayResult
            {
                disqualified = true,
                dqReason = "Invalid relay lineup (need 4 legs and 3 exchanges).",
                legTimes = new float[0],
                exchangeDeltas = new float[0],
            };
        }

        var legTimes = new float[4];
        for (int i = 0; i < 4; i++)
        {
            float flat = Mathf.Max(0f, legs[i].flatHundredTime);
            // Leg 1 is a standing start; legs 2–4 get the flying-start benefit.
            legTimes[i] = i == 0 ? flat : Mathf.Max(0f, flat - FlyingStartBonus);
        }

        var deltas = new float[3];
        for (int e = 0; e < 3; e++)
        {
            float q = Mathf.Clamp01(exchangeQualities[e]);
            if (q < DqQualityThreshold)
            {
                return new RelayResult
                {
                    disqualified = true,
                    dqReason = $"Exchange {e + 1} failed — baton passed outside the {ChangeoverZoneMetres:0} m zone.",
                    legTimes = legTimes,
                    exchangeDeltas = deltas,
                };
            }
            deltas[e] = ExchangeDelta(q);
        }

        float total = 0f;
        for (int i = 0; i < 4; i++) total += legTimes[i];
        for (int e = 0; e < 3; e++) total += deltas[e];

        float flatSum = 0f;
        for (int i = 0; i < 4; i++) flatSum += Mathf.Max(0f, legs[i].flatHundredTime);

        return new RelayResult
        {
            disqualified = false,
            dqReason = string.Empty,
            totalTime = total,
            legTimes = legTimes,
            exchangeDeltas = deltas,
            timeSavedVsFlatSum = flatSum - total,
        };
    }

    /// <summary>
    /// Time delta for one exchange given its quality. Neutral at 0.5; a gain (negative) above it,
    /// a loss (positive) below it. Continuous and monotonic so better timing is always rewarded.
    /// </summary>
    public static float ExchangeDelta(float quality01)
    {
        float q = Mathf.Clamp01(quality01);
        if (q >= 0.5f)
        {
            // 0.5 → 0, 1.0 → −ExchangeMaxGain
            return Mathf.Lerp(0f, -ExchangeMaxGain, (q - 0.5f) / 0.5f);
        }
        // 0.5 → 0, 0.0 → +ExchangeMaxLoss
        return Mathf.Lerp(0f, ExchangeMaxLoss, (0.5f - q) / 0.5f);
    }
}
