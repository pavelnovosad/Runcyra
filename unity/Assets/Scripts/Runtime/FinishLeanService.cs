using UnityEngine;

/// <summary>
/// Models the finish-line <b>dip</b>: timing the forward torso lean so the chest crosses the line
/// as early as possible. The clock stops on the torso, so a well-timed lean steals hundredths —
/// but leaning too early bleeds speed (you decelerate hunched over for metres) and can unbalance
/// you. The reward window is roughly one stride out.
///
/// <para>Pairs with the visual <c>PhotoFinishCameraSystem</c>: this decides the time delta, that
/// shows the photo. Pure, deterministic logic → identical for player and AI, fully unit-testable.</para>
/// </summary>
public static class FinishLeanService
{
    private const float TorsoReach = 0.40f;     // metres the chest projects ahead in a full lean
    private const float LeanDuration = 0.15f;   // seconds to complete the lean
    private const float DecelPerMeter = 0.018f; // time lost per metre spent leaning early
    private const float BellWidth = 0.6f;       // tolerance around the optimal lean point
    private const float OverEarlyMeters = 1.2f; // leaning this far before optimal → loss of balance
    private const float OverBalancePenalty = 0.05f;
    private const float MaxAggression = 1.6f;   // over-aggressive lean also unbalances

    public struct LeanResult
    {
        public float timeDelta;        // seconds; negative = time gained at the line
        public bool overBalanced;      // leaned too early/hard → stumble (commentary + small injury risk)
        public float optimalLeanMeters; // where the lean should have started, for UI feedback
    }

    /// <summary>
    /// Evaluates a finish lean. <paramref name="leanStartMeters"/> is how far before the line the
    /// lean began (0 = no lean), <paramref name="speedMps"/> the finishing speed, and
    /// <paramref name="aggression"/> (≈1) how hard the lean is thrown.
    /// </summary>
    public static LeanResult Evaluate(float leanStartMeters, float speedMps, float aggression = 1.0f)
    {
        float optimal = Mathf.Max(0.01f, speedMps) * LeanDuration;

        if (leanStartMeters <= 0f || speedMps <= 0f)
        {
            return new LeanResult { timeDelta = 0f, overBalanced = false, optimalLeanMeters = optimal };
        }

        // How much of the lean is completed by the line (a late lean only projects partway).
        float completion = Mathf.Min(1f, leanStartMeters / optimal);

        // Bell-shaped reward centred on the optimal lean point.
        float d = leanStartMeters - optimal;
        float bell = Mathf.Exp(-(d * d) / (2f * BellWidth * BellWidth));

        float maxGain = TorsoReach / speedMps;            // best-case seconds saved
        float gain = -maxGain * bell * completion * aggression;

        // Leaning earlier than optimal means running hunched and decelerating into the line.
        float early = Mathf.Max(0f, leanStartMeters - optimal);
        float penalty = early * DecelPerMeter * aggression;

        bool over = leanStartMeters > optimal + OverEarlyMeters || aggression > MaxAggression;
        if (over)
        {
            penalty += OverBalancePenalty;
        }

        return new LeanResult
        {
            timeDelta = gain + penalty,
            overBalanced = over,
            optimalLeanMeters = optimal,
        };
    }
}
