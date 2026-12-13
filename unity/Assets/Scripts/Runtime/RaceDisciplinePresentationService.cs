using UnityEngine;

public static class RaceDisciplinePresentationService
{
    public static string BuildHudEventLine(WorldGameState state, DisciplineData discipline, string weatherLabel, float windMetersPerSecond, bool windLegal)
    {
        state ??= new WorldGameState();
        bool chalIsMiddle = !state.dailyChallengeCompleted &&
                            (state.dailyChallengeTarget >= 60f);
        string chalTargetFmt = chalIsMiddle
            ? FormatMiddleDistanceTime(state.dailyChallengeTarget)
            : $"{state.dailyChallengeTarget:00.00}s";
        var challenge = state.dailyChallengeCompleted
            ? "Daily done"
            : $"Daily {state.dailyChallengeEvent}<{chalTargetFmt}";
        var athlete = string.IsNullOrEmpty(state.athleteName) ? "Athlete" : state.athleteName;
        var eventLabel = discipline != null ? discipline.eventName : state.focusEvent;
        var windLabel = windLegal ? "official" : "wind-aided";
        return $"{eventLabel} | {athlete} | {FormatWeather(weatherLabel)} {windMetersPerSecond:+0.0;-0.0;0.0} {windLabel} | {challenge}";
    }

    public static string BuildRhythmLabel(float tapQuality, int combo)
    {
        var label = tapQuality >= 0.82f ? "Elite" : tapQuality >= 0.58f ? "Locked" : "Searching";
        return $"Rhythm {label} | x{combo}";
    }

    /// <param name="isFieldEvent">True for Long Jump / Triple Jump — changes result label from time to distance.</param>
    public static string BuildFinishSummary(DisciplineData discipline, string weatherLabel, float windMetersPerSecond, float finishTime, float reactionTime, float peakSpeed, int bestCombo, string splitSummary, RaceProgressionResult reward, bool isFieldEvent = false)
    {
        var displayTarget = discipline?.displayDistance ?? 100f;
        var official = reward != null && !reward.WindLegalForRecord ? "WIND-AIDED" : "OFFICIAL";
        var medal = reward != null && !string.IsNullOrEmpty(reward.Medal) ? reward.Medal.ToUpperInvariant() : "FINAL";
        var place = reward != null ? $"P{reward.Place}" : "P--";
        var headline = reward != null
            ? reward.Place == 1 ? "CHAMPION FINISH" : reward.IsPersonalBest ? "PERSONAL BEST PERFORMANCE" : reward.Place <= 3 ? "PODIUM PERFORMANCE" : "OFFICIAL FINISH"
            : "OFFICIAL FINISH";
        var rewardSummary = reward != null ? $"\n{reward.Summary(finishTime, isFieldEvent)}" : string.Empty;
        // Show "8.05m" for field events; "1:47.34" for 800m/1500m; "9.84s" for sprints/hurdles.
        bool isMiddleDist = !isFieldEvent && (displayTarget >= 800f || finishTime >= 60f);
        string formattedTime = isMiddleDist
            ? FormatMiddleDistanceTime(finishTime)
            : $"{finishTime:00.00}s";
        var resultLine = isFieldEvent
            ? $"{finishTime:0.00}m  |  {place}  |  {medal}  |  {official}"
            : $"{formattedTime}  |  RT {reactionTime:0.000}s  |  Peak {peakSpeed:0.00} m/s  |  Combo {bestCombo}";
        return
            $"{headline}\n" +
            $"{displayTarget:0.#}m  |  {place}  |  {medal}  |  {official}\n" +
            $"{resultLine}\n" +
            $"{FormatWeather(weatherLabel)}  {windMetersPerSecond:+0.0;-0.0;0.0} m/s\n" +
            $"{splitSummary}\nReplay available{rewardSummary}";
    }

    /// <summary>Formats 800m/1500m finish times as "m:ss.xx" (e.g. "1:47.34").</summary>
    private static string FormatMiddleDistanceTime(float seconds)
    {
        int mins = Mathf.FloorToInt(seconds / 60f);
        float secs = seconds - mins * 60f;
        return $"{mins}:{secs:00.00}";
    }

    private static string FormatWeather(string value)
    {
        return value switch
        {
            "rain" => "Rain",
            "cold" => "Cold",
            "hot" => "Hot",
            _ => "Clear",
        };
    }
}
