using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Picks the best order for a 4×100 relay quartet. Each leg rewards different qualities — the
/// lead-off must start well and run the first bend, the back-straight legs reward flat speed, and
/// the anchor needs speed plus nerve to close under pressure. Brute-forces all 24 permutations
/// (cheap, exact) and returns the highest-scoring line-up. Pairs with
/// <see cref="RelayExchangeService"/>, which then simulates the exchanges.
///
/// Pure, deterministic logic → unit-testable.
/// </summary>
public static class RelayLegOptimizer
{
    public struct RelayRunner
    {
        public string name;
        public float speed;        // 0..1 flat 100 m speed
        public float bendAbility;  // 0..1 running the curve
        public float startAbility; // 0..1 blocks / reaction
        public float anchorNerve;  // 0..1 composure closing the race
    }

    public struct LegLineup
    {
        public RelayRunner[] byLeg;  // index 0 = lead-off … 3 = anchor
        public float fitScore;       // summed leg fit of the chosen order
    }

    /// <summary>Fit of a runner for a leg (0 = lead-off, 1 & 2 = middle, 3 = anchor).</summary>
    public static float LegFit(RelayRunner r, int leg) => leg switch
    {
        0 => 0.5f * r.startAbility + 0.4f * r.bendAbility + 0.1f * r.speed, // lead-off: start + first bend
        1 => 0.85f * r.speed + 0.15f * r.bendAbility,                       // back straight: flat speed
        2 => 0.6f * r.bendAbility + 0.4f * r.speed,                         // the curve again
        _ => 0.6f * r.speed + 0.4f * r.anchorNerve,                         // anchor: speed + nerve
    };

    /// <summary>
    /// Returns the highest-scoring leg order for exactly four runners. Returns an empty line-up if
    /// the input isn't four runners.
    /// </summary>
    public static LegLineup Optimize(RelayRunner[] runners)
    {
        if (runners == null || runners.Length != 4)
        {
            return new LegLineup { byLeg = new RelayRunner[0], fitScore = 0f };
        }

        int[] best = null;
        float bestScore = float.NegativeInfinity;

        foreach (var perm in Permutations4())
        {
            float score = 0f;
            for (int leg = 0; leg < 4; leg++)
            {
                score += LegFit(runners[perm[leg]], leg);
            }
            if (score > bestScore)
            {
                bestScore = score;
                best = perm;
            }
        }

        var order = new RelayRunner[4];
        for (int leg = 0; leg < 4; leg++)
        {
            order[leg] = runners[best[leg]];
        }
        return new LegLineup { byLeg = order, fitScore = bestScore };
    }

    /// <summary>Score of a specific (non-optimised) order, for comparison/UI.</summary>
    public static float ScoreOrder(RelayRunner[] orderedByLeg)
    {
        if (orderedByLeg == null || orderedByLeg.Length != 4)
        {
            return 0f;
        }
        float score = 0f;
        for (int leg = 0; leg < 4; leg++)
        {
            score += LegFit(orderedByLeg[leg], leg);
        }
        return score;
    }

    private static readonly int[][] Perms = BuildPermutations();

    private static IEnumerable<int[]> Permutations4() => Perms;

    private static int[][] BuildPermutations()
    {
        var list = new List<int[]>();
        int[] items = { 0, 1, 2, 3 };
        Permute(items, 0, list);
        return list.ToArray();
    }

    private static void Permute(int[] arr, int k, List<int[]> output)
    {
        if (k == arr.Length)
        {
            output.Add((int[])arr.Clone());
            return;
        }
        for (int i = k; i < arr.Length; i++)
        {
            (arr[k], arr[i]) = (arr[i], arr[k]);
            Permute(arr, k + 1, output);
            (arr[k], arr[i]) = (arr[i], arr[k]);
        }
    }
}
