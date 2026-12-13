using System;
using System.Collections.Generic;

/// <summary>
/// Official World Athletics combined-events scoring (the IAAF 2001 tables) for the decathlon
/// (men) and heptathlon (women).
///
/// <para>Each event's points are computed from one of two formulas:</para>
/// <list type="bullet">
///   <item><b>Track</b> (lower time = better): <c>points = floor(A · (B − P)^C)</c>, P in seconds.</item>
///   <item><b>Field</b> (longer/higher = better): <c>points = floor(A · (P − B)^C)</c>, P in
///   centimetres for jumps and metres for throws.</item>
/// </list>
///
/// Below the baseline (B) a performance scores 0 rather than going negative. Pure, deterministic,
/// dependency-free → fully unit-testable, and identical results for the player and AI opponents.
/// </summary>
public static class CombinedEventScoringService
{
    public enum Measure { TrackSeconds, JumpCentimetres, ThrowMetres }

    public readonly struct Coefficients
    {
        public readonly double A;
        public readonly double B;
        public readonly double C;
        public readonly Measure measure;

        public Coefficients(double a, double b, double c, Measure m)
        {
            A = a; B = b; C = c; measure = m;
        }
    }

    // ── Decathlon (men), in competition order over two days ─────────────────────────────────
    public enum DecathlonEvent
    {
        M100, LongJump, ShotPut, HighJump, M400,      // day 1
        M110H, Discus, PoleVault, Javelin, M1500       // day 2
    }

    // ── Heptathlon (women), competition order over two days ─────────────────────────────────
    public enum HeptathlonEvent
    {
        M100H, HighJump, ShotPut, M200,                // day 1
        LongJump, Javelin, M800                         // day 2
    }

    private static readonly Dictionary<DecathlonEvent, Coefficients> DecathlonTable = new()
    {
        { DecathlonEvent.M100,     new Coefficients(25.4347,   18.0, 1.81,  Measure.TrackSeconds) },
        { DecathlonEvent.LongJump, new Coefficients(0.14354,  220.0, 1.40,  Measure.JumpCentimetres) },
        { DecathlonEvent.ShotPut,  new Coefficients(51.39,      1.5, 1.05,  Measure.ThrowMetres) },
        { DecathlonEvent.HighJump, new Coefficients(0.8465,    75.0, 1.42,  Measure.JumpCentimetres) },
        { DecathlonEvent.M400,     new Coefficients(1.53775,   82.0, 1.81,  Measure.TrackSeconds) },
        { DecathlonEvent.M110H,    new Coefficients(5.74352,   28.5, 1.92,  Measure.TrackSeconds) },
        { DecathlonEvent.Discus,   new Coefficients(12.91,      4.0, 1.10,  Measure.ThrowMetres) },
        { DecathlonEvent.PoleVault,new Coefficients(0.2797,   100.0, 1.35,  Measure.JumpCentimetres) },
        { DecathlonEvent.Javelin,  new Coefficients(10.14,      7.0, 1.08,  Measure.ThrowMetres) },
        { DecathlonEvent.M1500,    new Coefficients(0.03768,  480.0, 1.85,  Measure.TrackSeconds) },
    };

    private static readonly Dictionary<HeptathlonEvent, Coefficients> HeptathlonTable = new()
    {
        { HeptathlonEvent.M100H,    new Coefficients(9.23076,   26.7, 1.835, Measure.TrackSeconds) },
        { HeptathlonEvent.HighJump, new Coefficients(1.84523,   75.0, 1.348, Measure.JumpCentimetres) },
        { HeptathlonEvent.ShotPut,  new Coefficients(56.0211,    1.5, 1.05,  Measure.ThrowMetres) },
        { HeptathlonEvent.M200,     new Coefficients(4.99087,   42.5, 1.81,  Measure.TrackSeconds) },
        { HeptathlonEvent.LongJump, new Coefficients(0.188807, 210.0, 1.41,  Measure.JumpCentimetres) },
        { HeptathlonEvent.Javelin,  new Coefficients(15.9803,    3.8, 1.04,  Measure.ThrowMetres) },
        { HeptathlonEvent.M800,     new Coefficients(0.11193,  254.0, 1.88,  Measure.TrackSeconds) },
    };

    /// <summary>Ordered decathlon events (day 1 then day 2).</summary>
    public static readonly DecathlonEvent[] DecathlonOrder =
    {
        DecathlonEvent.M100, DecathlonEvent.LongJump, DecathlonEvent.ShotPut, DecathlonEvent.HighJump, DecathlonEvent.M400,
        DecathlonEvent.M110H, DecathlonEvent.Discus, DecathlonEvent.PoleVault, DecathlonEvent.Javelin, DecathlonEvent.M1500,
    };

    /// <summary>Ordered heptathlon events (day 1 then day 2).</summary>
    public static readonly HeptathlonEvent[] HeptathlonOrder =
    {
        HeptathlonEvent.M100H, HeptathlonEvent.HighJump, HeptathlonEvent.ShotPut, HeptathlonEvent.M200,
        HeptathlonEvent.LongJump, HeptathlonEvent.Javelin, HeptathlonEvent.M800,
    };

    /// <summary>Points for one decathlon event. <paramref name="performance"/> in s / cm / m per the event.</summary>
    public static int ScoreDecathlon(DecathlonEvent ev, float performance)
        => ComputePoints(DecathlonTable[ev], performance);

    /// <summary>Points for one heptathlon event. <paramref name="performance"/> in s / cm / m per the event.</summary>
    public static int ScoreHeptathlon(HeptathlonEvent ev, float performance)
        => ComputePoints(HeptathlonTable[ev], performance);

    public static Coefficients GetDecathlonCoefficients(DecathlonEvent ev) => DecathlonTable[ev];
    public static Coefficients GetHeptathlonCoefficients(HeptathlonEvent ev) => HeptathlonTable[ev];

    /// <summary>Core points formula. Returns 0 below the baseline rather than a negative score.</summary>
    public static int ComputePoints(Coefficients c, float performance)
    {
        double basis = c.measure == Measure.TrackSeconds
            ? c.B - performance      // track: faster (smaller P) scores more
            : performance - c.B;     // field: farther/higher (bigger P) scores more

        if (basis <= 0d)
        {
            return 0;
        }

        double points = c.A * Math.Pow(basis, c.C);
        if (double.IsNaN(points) || points <= 0d)
        {
            return 0;
        }

        // World Athletics tables floor to whole points.
        return (int)Math.Floor(points);
    }

    /// <summary>Human-readable label and unit suffix for UI.</summary>
    public static string Label(DecathlonEvent ev) => ev switch
    {
        DecathlonEvent.M100 => "100 m",
        DecathlonEvent.LongJump => "Long Jump",
        DecathlonEvent.ShotPut => "Shot Put",
        DecathlonEvent.HighJump => "High Jump",
        DecathlonEvent.M400 => "400 m",
        DecathlonEvent.M110H => "110 m Hurdles",
        DecathlonEvent.Discus => "Discus",
        DecathlonEvent.PoleVault => "Pole Vault",
        DecathlonEvent.Javelin => "Javelin",
        DecathlonEvent.M1500 => "1500 m",
        _ => ev.ToString(),
    };

    public static string Label(HeptathlonEvent ev) => ev switch
    {
        HeptathlonEvent.M100H => "100 m Hurdles",
        HeptathlonEvent.HighJump => "High Jump",
        HeptathlonEvent.ShotPut => "Shot Put",
        HeptathlonEvent.M200 => "200 m",
        HeptathlonEvent.LongJump => "Long Jump",
        HeptathlonEvent.Javelin => "Javelin",
        HeptathlonEvent.M800 => "800 m",
        _ => ev.ToString(),
    };
}
