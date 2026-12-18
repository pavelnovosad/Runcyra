using UnityEngine;

/// <summary>
/// Generates realistic race tactics for AI opponents in the middle-distance events, turning a
/// tactical archetype into a per-segment pace plan that feeds
/// <see cref="MiddleDistanceTacticsService"/>. This makes 800/1500 m races dynamic: a front-runner
/// can blow up, a sit-and-kick rival pounces late. Pure, deterministic logic → unit-testable.
/// </summary>
public static class OpponentPacingService
{
    public enum DistanceTactic { FrontRunner, EvenPace, NegativeSplit, SitAndKick }

    /// <summary>
    /// Builds a pace plan (effort per equal segment, relative to even pace) for a tactic.
    /// </summary>
    public static float[] GeneratePacePlan(DistanceTactic tactic, int segments)
    {
        segments = Mathf.Max(1, segments);
        var plan = new float[segments];
        for (int i = 0; i < segments; i++)
        {
            float p = (i + 0.5f) / segments;   // normalised position along the race (0..1)
            plan[i] = PaceAt(tactic, p);
        }
        return plan;
    }

    private static float PaceAt(DistanceTactic tactic, float p) => tactic switch
    {
        // Out hard, fade badly.
        DistanceTactic.FrontRunner => 1.12f - 0.22f * p,
        // Flat.
        DistanceTactic.EvenPace => 1.0f,
        // Ease early, build through.
        DistanceTactic.NegativeSplit => 0.95f + 0.14f * p,
        // Sit in, then a big finishing kick over the last quarter.
        DistanceTactic.SitAndKick => p < 0.75f ? 0.98f : 0.98f + (p - 0.75f) / 0.25f * 0.20f,
        _ => 1.0f,
    };

    /// <summary>
    /// Picks a tactic for an AI runner from a seed and a speed bias (fast runners favour a kick,
    /// strength/endurance types favour front-running). Deterministic.
    /// </summary>
    public static DistanceTactic PickTactic(float speedBias01, int seed)
    {
        var rng = new System.Random(seed);
        float roll = (float)rng.NextDouble();
        float kickLean = Mathf.Clamp01(speedBias01);

        // Faster runners are more likely to sit and kick; others spread across the field.
        if (roll < 0.25f + 0.35f * kickLean) return DistanceTactic.SitAndKick;
        if (roll < 0.55f) return DistanceTactic.NegativeSplit;
        if (roll < 0.80f) return DistanceTactic.EvenPace;
        return DistanceTactic.FrontRunner;
    }
}
