using System;
using System.Collections.Generic;

/// <summary>One scored event inside a combined-event competition.</summary>
[Serializable]
public class CombinedEventEntry
{
    public string eventKey = string.Empty;   // enum name, e.g. "M100", "LongJump"
    public string label = string.Empty;      // display label, e.g. "100 m"
    public float performance = 0f;           // seconds / centimetres / metres per the event
    public int points = 0;
}

/// <summary>
/// Persistent state of an in-progress decathlon or heptathlon. Serializable so it can live on the
/// save state / be sent across the Flutter bridge. Drive it with <see cref="CombinedEventService"/>.
/// </summary>
[Serializable]
public class CombinedEventSession
{
    public bool isHeptathlon = false;
    // JsonUtility deserializes a cleared (null) session as an EMPTY instance,
    // which is shape-identical to a fresh decathlon. This flag, set only by
    // Start(), is the reliable activity marker across save/load round-trips.
    public bool started = false;
    public int currentIndex = 0;                                   // next event to contest
    public List<CombinedEventEntry> entries = new List<CombinedEventEntry>();
}

/// <summary>
/// Drives a <see cref="CombinedEventSession"/> through its ordered events, scoring each with the
/// official <see cref="CombinedEventScoringService"/> tables and tracking the running total.
/// Pure logic over the session object → fully unit-testable; the actual per-event gameplay
/// (reusing the existing race / field-event flow) just feeds a performance into
/// <see cref="RecordResult"/>.
/// </summary>
public static class CombinedEventService
{
    // Reference points for projections / "how good is this" framing.
    public const int DecathlonWorldRecord = 9126;   // Kevin Mayer, 2018
    public const int HeptathlonWorldRecord = 7291;  // Jackie Joyner-Kersee, 1988
    public const int DecathlonEliteBenchmark = 8000;
    public const int HeptathlonEliteBenchmark = 6500;

    public static CombinedEventSession Start(bool heptathlon)
    {
        return new CombinedEventSession
        {
            isHeptathlon = heptathlon,
            started = true,
            currentIndex = 0,
            entries = new List<CombinedEventEntry>(),
        };
    }

    public static int EventCount(CombinedEventSession s)
        => s != null && s.isHeptathlon
            ? CombinedEventScoringService.HeptathlonOrder.Length
            : CombinedEventScoringService.DecathlonOrder.Length;

    public static bool IsComplete(CombinedEventSession s)
        => s != null && s.currentIndex >= EventCount(s);

    public static int TotalPoints(CombinedEventSession s)
    {
        if (s?.entries == null)
        {
            return 0;
        }
        int sum = 0;
        foreach (var e in s.entries)
        {
            sum += e.points;
        }
        return sum;
    }

    /// <summary>Competition day for the current event (1 or 2), matching the real schedule split.</summary>
    public static int CurrentDay(CombinedEventSession s)
    {
        if (s == null)
        {
            return 1;
        }
        int firstDayCount = s.isHeptathlon ? 4 : 5;
        return s.currentIndex < firstDayCount ? 1 : 2;
    }

    public static string CurrentEventLabel(CombinedEventSession s)
    {
        if (s == null || IsComplete(s))
        {
            return string.Empty;
        }
        return s.isHeptathlon
            ? CombinedEventScoringService.Label(CombinedEventScoringService.HeptathlonOrder[s.currentIndex])
            : CombinedEventScoringService.Label(CombinedEventScoringService.DecathlonOrder[s.currentIndex]);
    }

    public static CombinedEventScoringService.Measure CurrentEventMeasure(CombinedEventSession s)
    {
        if (s == null || IsComplete(s))
        {
            return CombinedEventScoringService.Measure.TrackSeconds;
        }
        return s.isHeptathlon
            ? CombinedEventScoringService.GetHeptathlonCoefficients(CombinedEventScoringService.HeptathlonOrder[s.currentIndex]).measure
            : CombinedEventScoringService.GetDecathlonCoefficients(CombinedEventScoringService.DecathlonOrder[s.currentIndex]).measure;
    }

    /// <summary>
    /// Scores the current event with <paramref name="performance"/> (s / cm / m as appropriate),
    /// appends the result, advances to the next event and returns the points awarded.
    /// No-op returning 0 if the competition is already complete.
    /// </summary>
    public static int RecordResult(CombinedEventSession s, float performance)
    {
        if (s == null || IsComplete(s))
        {
            return 0;
        }

        int points;
        string key;
        string label;
        if (s.isHeptathlon)
        {
            var ev = CombinedEventScoringService.HeptathlonOrder[s.currentIndex];
            points = CombinedEventScoringService.ScoreHeptathlon(ev, performance);
            key = ev.ToString();
            label = CombinedEventScoringService.Label(ev);
        }
        else
        {
            var ev = CombinedEventScoringService.DecathlonOrder[s.currentIndex];
            points = CombinedEventScoringService.ScoreDecathlon(ev, performance);
            key = ev.ToString();
            label = CombinedEventScoringService.Label(ev);
        }

        s.entries.Add(new CombinedEventEntry
        {
            eventKey = key,
            label = label,
            performance = performance,
            points = points,
        });
        s.currentIndex++;
        return points;
    }

    /// <summary>World-record total for the active discipline (used for "% of WR" framing).</summary>
    public static int WorldRecordPoints(CombinedEventSession s)
        => s != null && s.isHeptathlon ? HeptathlonWorldRecord : DecathlonWorldRecord;

    /// <summary>
    /// Linear projection of the final score from the events completed so far
    /// (average points/event × total events). Returns the final total once complete.
    /// </summary>
    public static int ProjectedFinalScore(CombinedEventSession s)
    {
        if (s == null || s.entries == null || s.entries.Count == 0)
        {
            return 0;
        }
        int total = TotalPoints(s);
        if (IsComplete(s))
        {
            return total;
        }
        double avg = (double)total / s.entries.Count;
        return (int)Math.Round(avg * EventCount(s));
    }
}
