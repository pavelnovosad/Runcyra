using System;
using UnityEngine;

/// <summary>
/// Creates the player-facing race briefing from deterministic venue conditions.
///
/// This is deliberately pure logic: the lobby, the in-race presentation, and a
/// replay can all use the identical conditions without relying on scene state.
/// It turns weather from a decorative label into a legible pre-race decision.
/// </summary>
public static class VenueRaceBriefingService
{
    public struct Briefing
    {
        public MeetConditionsService.MeetConditions conditions;
        public int seed;
        public bool windLegal;
        public float sprintTimeMultiplier;
        public string headline;
        public string tacticalCue;
        public string visualPreset;
    }

    /// <summary>Stable across platforms and .NET sessions (unlike string.GetHashCode()).</summary>
    public static int StableSeed(string meetId, int season, int week)
    {
        unchecked
        {
            uint hash = 2166136261;
            var text = $"{meetId ?? "local_opener"}|{Mathf.Max(1, season)}|{Mathf.Max(1, week)}";
            for (var i = 0; i < text.Length; i++)
            {
                hash ^= text[i];
                hash *= 16777619;
            }
            return (int)(hash & 0x7fffffff);
        }
    }

    public static Briefing Build(string meetId, string tier, string eventName, int season, int week)
    {
        var seed = StableSeed(meetId, season, week);
        var conditions = MeetConditionsService.Generate(tier, seed);
        var normalizedEvent = (eventName ?? "100m").Trim().ToUpperInvariant();
        var legal = IsRecordWindLegal(normalizedEvent, conditions.windMps);

        return new Briefing
        {
            conditions = conditions,
            seed = seed,
            windLegal = legal,
            sprintTimeMultiplier = MeetConditionsService.SprintTimeMultiplier(conditions),
            headline = BuildHeadline(conditions, legal),
            tacticalCue = BuildTacticalCue(conditions, normalizedEvent),
            visualPreset = SelectVisualPreset(conditions),
        };
    }

    /// <summary>Wind readings govern record legality only for sprint/jump events.</summary>
    public static bool IsRecordWindLegal(string eventName, float windMps)
    {
        var normalizedEvent = (eventName ?? string.Empty).Trim().ToUpperInvariant();
        var windRelevant = normalizedEvent is "60M" or "100M" or "200M" or "100H" or "110H"
            or "100M HURDLES" or "110M HURDLES" or "LJ" or "LONG JUMP" or "TJ" or "TRIPLE JUMP";
        return !windRelevant || windMps <= 2f;
    }

    private static string BuildHeadline(MeetConditionsService.MeetConditions c, bool legal)
    {
        var wind = c.windMps >= 0f ? $"+{c.windMps:0.0}" : $"{c.windMps:0.0}";
        var legality = legal ? "record-legal" : "wind-assisted";
        var altitude = c.altitudeMetres >= 800f ? " at altitude" : string.Empty;
        return $"{Title(c.weather)}, {c.temperatureC:0}°C · wind {wind} m/s · {legality}{altitude}";
    }

    private static string BuildTacticalCue(MeetConditionsService.MeetConditions c, string eventName)
    {
        var distanceRace = eventName is "800M" or "1500M";
        if (c.weather == "rain")
            return distanceRace ? "Stay relaxed in the pack; wet bends punish sudden moves." : "Drive cleanly from the blocks; the wet track rewards patience.";
        if (c.windMps <= -1.5f)
            return distanceRace ? "Use the pack on the back straight and save your move for shelter." : "Keep your hips tall through the headwind; do not force the first half.";
        if (c.windMps >= 1.8f)
            return "Fast conditions today. Commit to your rhythm, but remember the wind reading for records.";
        if (c.weather == "hot")
            return distanceRace ? "Protect energy through the early laps; heat will amplify a fast opening." : "Finish hydration and stay composed through the call room.";
        if (c.altitudeMetres >= 1200f && distanceRace)
            return "Thin air changes the final lap. Settle early and delay your kick.";
        return distanceRace ? "Run your planned splits and respond only to decisive moves." : "Trust your start mechanics and build through the final third.";
    }

    private static string SelectVisualPreset(MeetConditionsService.MeetConditions c)
    {
        if (c.weather == "rain") return "rain_day";
        if (c.weather == "hot") return "hot_afternoon";
        if (c.weather == "overcast") return "overcast_soft";
        if (c.altitudeMetres >= 800f) return "altitude_clear";
        return "clear_day";
    }

    private static string Title(string weather) => (weather ?? "clear") switch
    {
        "rain" => "Rain",
        "hot" => "Heat",
        "windy" => "Windy",
        "overcast" => "Overcast",
        _ => "Clear",
    };
}
