using System.Text;

/// <summary>
/// Turns the live combined-event state into display strings for the scoreboard UI. Pure string
/// formatting (no UnityEngine.UI dependency) → unit-testable, and reusable by the in-game HUD and
/// any Flutter-side mirror.
/// </summary>
public static class CombinedEventScoreboardFormatter
{
    /// <summary>Header line, e.g. "DECATHLON · Event 3/10 · Shot Put · Day 1".</summary>
    public static string FormatTitle(WorldGameState state)
    {
        if (!CombinedEventOrchestrator.IsActive(state))
        {
            return "No combined event in progress";
        }

        var session = state.combinedEventSession;
        string discipline = CombinedEventOrchestrator.IsHeptathlon(state) ? "HEPTATHLON" : "DECATHLON";

        if (CombinedEventOrchestrator.IsComplete(state))
        {
            return $"{discipline} · FINAL · {CombinedEventOrchestrator.TotalPoints(state)} pts";
        }

        int index = session.currentIndex + 1;
        int count = CombinedEventService.EventCount(session);
        int day = CombinedEventService.CurrentDay(session);
        return $"{discipline} · Event {index}/{count} · {CombinedEventOrchestrator.CurrentEventLabel(state)} · Day {day}";
    }

    /// <summary>
    /// The standings block — one row per competitor, "▶" marking the player, top
    /// <paramref name="maxRows"/> shown.
    /// </summary>
    public static string FormatStandings(WorldGameState state, string playerName, int maxRows = 8)
    {
        var standings = CombinedEventOrchestrator.Standings(state, playerName);
        var sb = new StringBuilder();
        int shown = 0;
        foreach (var s in standings)
        {
            if (shown >= maxRows)
            {
                break;
            }
            string marker = s.isPlayer ? "▶" : "  ";
            sb.AppendLine($"{marker} {s.rank,2}.  {Truncate(s.name, 16),-16} {s.points,5} pts");
            shown++;
        }
        return sb.ToString().TrimEnd();
    }

    /// <summary>Footer with the player's running total, projection and gap to the world record.</summary>
    public static string FormatFooter(WorldGameState state, string playerName)
    {
        if (!CombinedEventOrchestrator.IsActive(state))
        {
            return string.Empty;
        }
        int total = CombinedEventOrchestrator.TotalPoints(state);
        int projected = CombinedEventOrchestrator.ProjectedFinalScore(state);
        int rank = CombinedEventOrchestrator.PlayerRank(state, playerName);
        int wr = CombinedEventService.WorldRecordPoints(state.combinedEventSession);
        return $"Total {total}  ·  Projected {projected}  ·  Rank {rank}  ·  WR {wr}";
    }

    private static string Truncate(string s, int max)
    {
        if (string.IsNullOrEmpty(s))
        {
            return string.Empty;
        }
        return s.Length <= max ? s : s.Substring(0, max - 1) + "…";
    }
}
