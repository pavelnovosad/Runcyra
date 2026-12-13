using System;
using UnityEngine;

/// <summary>
/// Deterministically generates the environmental conditions for a meet — wind, temperature,
/// altitude, weather — and exposes their competitive effects. Ties together the wind/altitude
/// inputs of <see cref="FieldEventPerformanceService"/> and the ±2.0 m/s legal-wind rule with the
/// rest of the sim, so a venue feels distinct and a tailwind genuinely matters.
///
/// Seeded → the same meet always has the same conditions (fair for leaderboards/replays).
/// </summary>
public static class MeetConditionsService
{
    public struct MeetConditions
    {
        public float windMps;        // along the straight: + tailwind, − headwind
        public float temperatureC;
        public float altitudeMetres;
        public float humidity01;
        public string weather;       // "clear" | "overcast" | "rain" | "hot" | "windy"
    }

    /// <summary>Generates conditions for a meet of the given tier. Deterministic for a seed.</summary>
    public static MeetConditions Generate(string tier, int seed)
    {
        var rng = new System.Random(seed);

        // Higher tiers tend to be staged at well-appointed, often warmer venues.
        float tierWarmth = (tier ?? "local").ToLowerInvariant() switch
        {
            "world" or "diamond" => 3f,
            "continental" => 2f,
            "national" => 1f,
            _ => 0f,
        };

        float wind = (float)(rng.NextDouble() * 6.0 - 3.0);          // −3 .. +3 m/s
        float temp = 14f + tierWarmth + (float)(rng.NextDouble() * 16.0); // ~14..33 °C
        float altitude = rng.NextDouble() < 0.25 ? (float)(rng.NextDouble() * 2200.0) : 0f; // some venues at altitude
        float humidity = (float)(rng.NextDouble());

        string weather;
        double roll = rng.NextDouble();
        if (temp >= 30f) weather = "hot";
        else if (Mathf.Abs(wind) >= 2.2f) weather = "windy";
        else if (roll < 0.15) weather = "rain";
        else if (roll < 0.40) weather = "overcast";
        else weather = "clear";

        return new MeetConditions
        {
            windMps = (float)Math.Round(wind, 1),
            temperatureC = (float)Math.Round(temp, 1),
            altitudeMetres = (float)Math.Round(altitude),
            humidity01 = (float)Math.Round(humidity, 2),
            weather = weather,
        };
    }

    /// <summary>Sprint/jump wind is legal for records up to +2.0 m/s.</summary>
    public static bool IsSprintWindLegal(MeetConditions c) => c.windMps <= 2.0f;

    /// <summary>
    /// Multiplier on a sprint finish time from the conditions (≈1.0). Tailwind and thin air make
    /// it faster (&lt;1); headwind, cold/hot extremes and rain make it slower (&gt;1).
    /// </summary>
    public static float SprintTimeMultiplier(MeetConditions c)
    {
        float m = 1.0f;

        // Wind: ~0.5 % per m/s along the straight (tailwind faster).
        m -= Mathf.Clamp(c.windMps, -4f, 4f) * 0.005f;

        // Temperature: an ideal ~22 °C; both cold and heat cost a little.
        m += Mathf.Abs(c.temperatureC - 22f) * 0.0008f;

        // Rain: slicker blocks/track.
        if (c.weather == "rain")
        {
            m += 0.005f;
        }

        // Altitude: thinner air = less aerodynamic drag over the sprint.
        m -= c.altitudeMetres / 1000f * 0.003f;

        return Mathf.Clamp(m, 0.95f, 1.06f);
    }

    public static string Describe(MeetConditions c)
    {
        string windDir = c.windMps >= 0f ? $"+{c.windMps:F1}" : $"{c.windMps:F1}";
        string legal = IsSprintWindLegal(c) ? "legal" : "wind-aided";
        string alt = c.altitudeMetres > 100f ? $", {c.altitudeMetres:F0} m altitude" : string.Empty;
        return $"{c.weather}, {c.temperatureC:F0} °C, wind {windDir} m/s ({legal}){alt}";
    }
}
