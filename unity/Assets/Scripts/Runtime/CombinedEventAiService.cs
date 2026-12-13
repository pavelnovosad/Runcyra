using System;
using System.Collections.Generic;

/// <summary>
/// Generates AI rivals for a combined event and builds the live standings (player + AI) as the
/// competition unfolds. Deterministic given a seed → reproducible meets, fair ghost/replay, and
/// fully unit-testable.
///
/// <para>AI competitors are generated as <b>per-event point lines</b> rather than raw marks: each
/// rival is given a target total around a tier average, distributed across the events with a
/// per-event bias so some rivals are throwers, some sprinters. Standings only ever count the
/// events completed so far, so the leaderboard updates realistically between events.</para>
/// </summary>
public static class CombinedEventAiService
{
    private const int MinEventPoints = 150;
    private const int MaxEventPoints = 1100;

    private static readonly string[] NamePool =
    {
        "Voss", "Karlsen", "Moreau", "Petrov", "Adeyemi", "Tanaka", "Brennan", "Costa",
        "Novak", "Haas", "Ferreira", "Olsen", "Diallo", "Rossi", "Walsh", "Berg",
    };

    [System.Serializable]
    public class AiCompetitor
    {
        public string name;
        public int[] eventPoints;   // points scored in each event (length = event count)

        public int Total
        {
            get
            {
                int s = 0;
                if (eventPoints != null)
                {
                    foreach (var p in eventPoints) s += p;
                }
                return s;
            }
        }

        public int PointsThrough(int eventsCompleted)
        {
            int s = 0;
            if (eventPoints != null)
            {
                int n = Math.Min(eventsCompleted, eventPoints.Length);
                for (int i = 0; i < n; i++) s += eventPoints[i];
            }
            return s;
        }
    }

    public struct Standing
    {
        public string name;
        public bool isPlayer;
        public int points;
        public int rank;
    }

    /// <summary>
    /// Generates <paramref name="count"/> AI rivals for a decathlon (or heptathlon), each totalling
    /// roughly <paramref name="targetAverageScore"/> points. Deterministic for a given seed.
    /// </summary>
    public static List<AiCompetitor> GenerateField(bool heptathlon, int count, int targetAverageScore, int seed)
    {
        int eventCount = heptathlon
            ? CombinedEventScoringService.HeptathlonOrder.Length
            : CombinedEventScoringService.DecathlonOrder.Length;

        var rng = new Random(seed);
        var field = new List<AiCompetitor>(Math.Max(0, count));

        for (int c = 0; c < count; c++)
        {
            // Each rival's total wobbles around the tier average (±~8%).
            double totalBias = 1.0 + (rng.NextDouble() - 0.5) * 0.16;
            int target = (int)Math.Round(targetAverageScore * totalBias);

            // Per-event weights → some events are this athlete's strengths.
            var weights = new double[eventCount];
            double sum = 0;
            for (int e = 0; e < eventCount; e++)
            {
                double w = 0.6 + rng.NextDouble() * 0.8;   // 0.6 .. 1.4
                weights[e] = w;
                sum += w;
            }

            var points = new int[eventCount];
            for (int e = 0; e < eventCount; e++)
            {
                int p = (int)Math.Round(target * weights[e] / sum);
                points[e] = Math.Clamp(p, MinEventPoints, MaxEventPoints);
            }

            field.Add(new AiCompetitor
            {
                name = NamePool[(c + seed) % NamePool.Length] + " " + (char)('A' + (c % 26)),
                eventPoints = points,
            });
        }

        return field;
    }

    /// <summary>
    /// Builds the current standings, counting only the events the player has completed so far
    /// (everyone is compared over the same number of events). Sorted by points descending with
    /// contiguous ranks; ties share the lower rank number.
    /// </summary>
    public static List<Standing> BuildStandings(CombinedEventSession playerSession,
                                                List<AiCompetitor> field, string playerName)
    {
        int eventsCompleted = playerSession?.entries?.Count ?? 0;

        var standings = new List<Standing>
        {
            new Standing
            {
                name = string.IsNullOrEmpty(playerName) ? "You" : playerName,
                isPlayer = true,
                points = CombinedEventService.TotalPoints(playerSession),
            }
        };

        if (field != null)
        {
            foreach (var ai in field)
            {
                standings.Add(new Standing
                {
                    name = ai.name,
                    isPlayer = false,
                    points = ai.PointsThrough(eventsCompleted),
                });
            }
        }

        standings.Sort((a, b) => b.points.CompareTo(a.points));

        // Assign ranks (1-based); equal point totals share a rank.
        for (int i = 0; i < standings.Count; i++)
        {
            var s = standings[i];
            s.rank = (i > 0 && standings[i - 1].points == s.points) ? standings[i - 1].rank : i + 1;
            standings[i] = s;
        }

        return standings;
    }

    /// <summary>Convenience: the player's current placing (1-based) in the field.</summary>
    public static int PlayerRank(CombinedEventSession playerSession, List<AiCompetitor> field, string playerName)
    {
        foreach (var s in BuildStandings(playerSession, field, playerName))
        {
            if (s.isPlayer) return s.rank;
        }
        return 1;
    }
}
