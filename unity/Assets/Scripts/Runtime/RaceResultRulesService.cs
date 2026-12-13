using System.Collections.Generic;
using UnityEngine;

public static class RaceResultRulesService
{
    public static int DrawLane(WorldGameState state, DisciplineData discipline, int entrantIndex)
    {
        var laneCount = discipline != null && discipline.displayDistance >= 800f ? 12 : 8;
        var seed = Mathf.Abs((state?.season ?? 1) * 97 + (state?.seasonWeek ?? 1) * 31 + entrantIndex * 17 + (discipline?.eventName?.GetHashCode() ?? 0));
        return seed % laneCount + 1;
    }

    public static float ComputeLaneBias(DisciplineData discipline, int lane)
    {
        if (discipline == null)
        {
            return 0f;
        }

        if (discipline.displayDistance <= 100f && !discipline.hurdles)
        {
            return 0f;
        }

        var centerLane = 4.5f;
        var distanceFromCenter = Mathf.Abs(lane - centerLane);
        var baseBias = distanceFromCenter * 0.01f;
        return baseBias + discipline.laneStagger * 0.001f;
    }

    public static bool IsWindLegal(DisciplineData discipline, float windMetersPerSecond)
    {
        if (discipline == null)
        {
            return windMetersPerSecond <= 2.0f;
        }

        if (!discipline.windSensitive || !discipline.supportsWindRecord)
        {
            return true;
        }

        // Per World Athletics rules, wind only affects records for:
        //   100m, 200m, 100m hurdles (women), 110m hurdles (men), Long Jump, Triple Jump.
        // All events over 200m (including 400m hurdles) are NOT wind-sensitive for records.
        if (discipline.displayDistance > 200f)
        {
            return true;
        }

        return windMetersPerSecond <= 2.0f;
    }

    /// <summary>
    /// Calculates the player's finishing place.
    /// For track events (lower time = better): place increments when an opponent's time is lower.
    /// For field events (higher distance = better): place increments when an opponent's distance is higher.
    /// </summary>
    public static int CalculatePlace(float finishTime, IReadOnlyList<float> opponentFinishTimes,
        bool isFieldEvent = false)
    {
        var place = 1;
        if (opponentFinishTimes == null)
        {
            return place;
        }

        for (var i = 0; i < opponentFinishTimes.Count; i++)
        {
            if (opponentFinishTimes[i] > 0f)
            {
                // Track: opponent with lower time is ahead. Field: opponent with higher distance is ahead.
                bool opponentAhead = isFieldEvent
                    ? opponentFinishTimes[i] > finishTime
                    : opponentFinishTimes[i] < finishTime;
                if (opponentAhead) place++;
            }
        }

        return place;
    }
}
