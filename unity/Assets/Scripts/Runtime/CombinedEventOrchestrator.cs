using System.Collections.Generic;

/// <summary>
/// High-level driver that ties the combined-event systems together on a <see cref="WorldGameState"/>:
/// the <see cref="CombinedEventSession"/> (scoring/sequence), <see cref="CombinedEventAiService"/>
/// rivals/standings, and <see cref="FieldEventPerformanceService"/> for the field marks. This is the
/// single entry point the scene/bridge calls to start a decathlon/heptathlon, submit each event's
/// result, and read the live standings — the session lives on the save state so it survives app
/// restarts.
///
/// <para>Pure state mutation (no file I/O) so it stays unit-testable; the caller persists via
/// <c>WorldGameStateStore.Save</c>.</para>
/// </summary>
public static class CombinedEventOrchestrator
{
    /// <summary>Begins a new combined event, generating a rival field. Replaces any in progress.</summary>
    public static void Start(WorldGameState state, bool heptathlon, int seed,
                             int rivalCount = 7, int targetScore = 8000)
    {
        if (state == null)
        {
            return;
        }
        state.combinedEventSession = CombinedEventService.Start(heptathlon);
        state.combinedEventRivals = CombinedEventAiService.GenerateField(heptathlon, rivalCount, targetScore, seed);
    }

    // JsonUtility round-trips a cleared (null) session as an empty instance, so
    // null-check alone reads "active" after every save/load. The started flag is
    // authoritative; legacy saves (pre-flag) count as active when they show real
    // progress (events contested or results recorded).
    public static bool IsActive(WorldGameState state)
    {
        var session = state?.combinedEventSession;
        if (session == null)
        {
            return false;
        }
        if (session.started)
        {
            return true;
        }
        return session.currentIndex > 0 || (session.entries != null && session.entries.Count > 0);
    }

    public static bool IsComplete(WorldGameState state)
        => IsActive(state) && CombinedEventService.IsComplete(state.combinedEventSession);

    public static bool IsHeptathlon(WorldGameState state)
        => IsActive(state) && state.combinedEventSession.isHeptathlon;

    public static string CurrentEventLabel(WorldGameState state)
        => IsActive(state) ? CombinedEventService.CurrentEventLabel(state.combinedEventSession) : string.Empty;

    public static CombinedEventScoringService.Measure CurrentMeasure(WorldGameState state)
        => IsActive(state)
            ? CombinedEventService.CurrentEventMeasure(state.combinedEventSession)
            : CombinedEventScoringService.Measure.TrackSeconds;

    /// <summary>
    /// Submits a raw performance already in the scoring unit (seconds for track, cm for bars,
    /// m for throws). Returns the points awarded, or 0 if no event is active / it's complete.
    /// </summary>
    public static int SubmitScoringPerformance(WorldGameState state, float performanceInScoringUnits)
    {
        if (!IsActive(state) || IsComplete(state))
        {
            return 0;
        }
        return CombinedEventService.RecordResult(state.combinedEventSession, performanceInScoringUnits);
    }

    /// <summary>
    /// Submits a field-event attempt: computes the mark from the athlete's stats and the minigame
    /// execution quality, scores it (handling the m↔cm unit), and advances the event. Returns the
    /// computed mark (metres / foul flag).
    /// </summary>
    public static FieldEventPerformanceService.FieldResult SubmitFieldAttempt(
        WorldGameState state, FieldEventPerformanceService.FieldEvent ev, float inputQuality,
        float wind = 0f, float altitudeMetres = 0f)
    {
        var mark = FieldEventPerformanceService.Compute(ev, state, inputQuality, wind, altitudeMetres);
        if (IsActive(state) && !IsComplete(state))
        {
            float scoringValue = FieldEventPerformanceService.ToScoringUnit(ev, mark.foul ? 0f : mark.result);
            CombinedEventService.RecordResult(state.combinedEventSession, scoringValue);
        }
        return mark;
    }

    public static int TotalPoints(WorldGameState state)
        => IsActive(state) ? CombinedEventService.TotalPoints(state.combinedEventSession) : 0;

    public static int ProjectedFinalScore(WorldGameState state)
        => IsActive(state) ? CombinedEventService.ProjectedFinalScore(state.combinedEventSession) : 0;

    public static List<CombinedEventAiService.Standing> Standings(WorldGameState state, string playerName)
        => CombinedEventAiService.BuildStandings(state?.combinedEventSession, state?.combinedEventRivals, playerName);

    public static int PlayerRank(WorldGameState state, string playerName)
        => CombinedEventAiService.PlayerRank(state?.combinedEventSession, state?.combinedEventRivals, playerName);

    /// <summary>Ends the combined event and clears it from the save state.</summary>
    public static void Finish(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }
        state.combinedEventSession = null;
        state.combinedEventRivals = null;
    }
}
