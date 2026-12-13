using System;
using UnityEngine;

public static class WorldAthleticsDecathlonScorer
{
    public enum DecathlonEvent
    {
        Run_100m = 0,
        Sprint_100m = 0, // Den 1 - Rychlost v sekundách (např. 10.35 s)
        LongJump = 1,    // Den 1 - Vzdálenost v metrech (např. 7.85 m -> přepočte se na 785 cm)
        ShotPut = 2,     // Den 1 - Vzdálenost v metrech (např. 15.80 m)
        HighJump = 3,    // Den 1 - Výška v metrech (např. 2.08 m -> přepočte se na 208 cm)
        Run_400m = 4,
        Sprint_400m = 4, // Den 1 - Čas v sekundách (např. 47.20 s)
        Hurdles_110m = 5,// Den 2 - Čas v sekundách (např. 13.80 s)
        DiscusThrow = 6, // Den 2 - Vzdálenost v metrech (např. 48.50 m)
        PoleVault = 7,   // Den 2 - Výška v metrech (např. 5.20 m -> přepočte se na 520 cm)
        JavelinThrow = 8,// Den 2 - Vzdálenost v metrech (např. 66.40 m)
        Run_1500m = 9    // Den 2 - Čas v sekundách (např. 265.0 s = 4:25.00)
    }

    private struct ScoringConstants
    {
        public double A, B, C;
        public bool isTrackEvent;
        public bool convertMetersToCentimeters;

        public ScoringConstants(double a, double b, double c, bool isTrack, bool toCm = false)
        {
            A = a; B = b; C = c;
            isTrackEvent = isTrack;
            convertMetersToCentimeters = toCm;
        }
    }

    // Oficiální konstanty World Athletics pro mužský desetiboj (plně elektronické měření času FAT)
    private static readonly ScoringConstants[] OfficialTable = new ScoringConstants[]
    {
        new ScoringConstants(25.4347, 18.00, 1.81, isTrack: true),                 // 100 m
        new ScoringConstants(0.14354, 220.0, 1.40, isTrack: false, toCm: true),    // Skok daleký (cm)
        new ScoringConstants(51.39,   1.50,  1.05, isTrack: false),                // Vrh koulí (m)
        new ScoringConstants(0.8465,  75.0,  1.42, isTrack: false, toCm: true),    // Skok vysoký (cm)
        new ScoringConstants(1.53775, 82.00, 1.81, isTrack: true),                 // 400 m
        new ScoringConstants(5.74352, 28.50, 1.92, isTrack: true),                 // 110 m překážek
        new ScoringConstants(12.91,   4.00,  1.10, isTrack: false),                // Hod diskem (m)
        new ScoringConstants(0.2797,  100.0, 1.35, isTrack: false, toCm: true),    // Skok o tyči (cm)
        new ScoringConstants(10.14,   7.00,  1.08, isTrack: false),                // Hod oštěpem (m)
        new ScoringConstants(0.03768, 480.0, 1.85, isTrack: true)                  // 1500 m (s)
    };

    /// <summary>
    /// Vypočítá přesný počet bodů v desetiboji podle pravidel World Athletics.
    /// Pro běhy zadej čas v sekundách (např. 10.42f), pro skoky a hody zadej výkon v metrech (např. 7.84f).
    /// </summary>
    public static int CalculatePoints(DecathlonEvent discipline, float performanceValue)
    {
        int idx = (int)discipline;
        if (idx < 0 || idx >= OfficialTable.Length) return 0;

        ScoringConstants k = OfficialTable[idx];
        double m = k.convertMetersToCentimeters ? (performanceValue * 100.0) : performanceValue;

        double diff = k.isTrackEvent ? (k.B - m) : (m - k.B);
        if (diff <= 0.0)
            return 0;

        int points = (int)Math.Floor(k.A * Math.Pow(diff, k.C));
        return Mathf.Max(0, points);
    }
}
