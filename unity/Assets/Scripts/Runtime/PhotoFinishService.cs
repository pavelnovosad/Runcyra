using System.Collections.Generic;

/// <summary>
/// Resolves a close finish by torso-crossing time. Each athlete's effective time is their running
/// time plus the gain/loss from their finish dip (<see cref="FinishLeanService"/>), so a perfectly
/// timed lean can pip a faster runner — exactly the drama the photo-finish camera captures. Orders
/// the field, computes margins, and flags a finish too close to separate by eye.
///
/// Pure, deterministic logic → unit-testable; pairs with the visual <c>PhotoFinishCameraSystem</c>.
/// </summary>
public static class PhotoFinishService
{
    /// <summary>Top-two margins below this (seconds) are "too close to call" → a photo finish.</summary>
    public const float PhotoFinishThreshold = 0.010f;

    public struct Entry
    {
        public int lane;
        public string name;
        public float rawTime;     // running time to the line (seconds)
        public float leanDelta;   // finish-dip time delta (negative = gained)
    }

    public struct Finisher
    {
        public int lane;
        public string name;
        public float rawTime;
        public float leanDelta;
        public float finalTime;        // rawTime + leanDelta
        public int place;              // 1-based; ties share the lower place
        public float marginToWinner;   // seconds behind the winner (0 for the winner)
        public float marginToAhead;    // seconds behind the athlete immediately ahead
    }

    /// <summary>Orders the field by effective (torso-crossing) time and computes places/margins.</summary>
    public static List<Finisher> Resolve(IReadOnlyList<Entry> entries)
    {
        var result = new List<Finisher>();
        if (entries == null || entries.Count == 0)
        {
            return result;
        }

        foreach (var e in entries)
        {
            result.Add(new Finisher
            {
                lane = e.lane,
                name = e.name,
                rawTime = e.rawTime,
                leanDelta = e.leanDelta,
                finalTime = e.rawTime + e.leanDelta,
            });
        }

        result.Sort((a, b) => a.finalTime.CompareTo(b.finalTime));

        float winnerTime = result[0].finalTime;
        for (int i = 0; i < result.Count; i++)
        {
            var f = result[i];
            // Ties (identical effective time) share the lower place number.
            f.place = (i > 0 && Mathf2Equal(result[i - 1].finalTime, f.finalTime)) ? result[i - 1].place : i + 1;
            f.marginToWinner = f.finalTime - winnerTime;
            f.marginToAhead = i == 0 ? 0f : f.finalTime - result[i - 1].finalTime;
            result[i] = f;
        }

        return result;
    }

    /// <summary>True if the top two finishers are within <see cref="PhotoFinishThreshold"/>.</summary>
    public static bool IsPhotoFinish(List<Finisher> results)
    {
        if (results == null || results.Count < 2)
        {
            return false;
        }
        return results[1].finalTime - results[0].finalTime < PhotoFinishThreshold;
    }

    /// <summary>Formats the winning margin for broadcast, e.g. "0.003 s" or "photo finish".</summary>
    public static string DescribeMargin(List<Finisher> results)
    {
        if (results == null || results.Count < 2)
        {
            return results != null && results.Count == 1 ? "uncontested" : string.Empty;
        }
        float margin = results[1].finalTime - results[0].finalTime;
        if (margin <= 0.0005f)
        {
            return "dead heat";
        }
        return margin < PhotoFinishThreshold ? $"photo finish — {margin:F3} s" : $"won by {margin:F2} s";
    }

    private static bool Mathf2Equal(float a, float b) => a == b || System.Math.Abs(a - b) < 0.00001f;
}
