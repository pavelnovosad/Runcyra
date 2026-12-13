using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Disciplines
{
    public enum DecathlonEvent
    {
        M100m,
        LongJump,
        ShotPut,
        HighJump,
        M400m,
        M110mHurdles,
        DiscusThrow,
        PoleVault,
        JavelinThrow,
        M1500m
    }

    public enum HeptathlonEvent
    {
        W100mHurdles,
        HighJump,
        ShotPut,
        W200m,
        LongJump,
        JavelinThrow,
        W800m
    }

    /// <summary>
    /// Official World Athletics (IAAF) Combined Events Scoring Engine.
    /// Implements exact non-linear scoring power formulas:
    /// Track: Points = INT( a * (b - T)^c )
    /// Field: Points = INT( a * (D - b)^c )
    /// </summary>
    public static class DecathlonHeptathlonScoringEngine
    {
        // -------------------------------------------------------------
        // World Athletics Decathlon Scoring Coefficients (Men)
        // -------------------------------------------------------------
        // Format: (a, b, c, isTrackEvent)
        // Track: T in seconds; Jumps: D in centimeters; Throws: D in meters
        private static readonly Dictionary<DecathlonEvent, (double a, double b, double c, bool isTrack)> DecathlonCoefficients =
            new Dictionary<DecathlonEvent, (double, double, double, bool)>
            {
                { DecathlonEvent.M100m, (25.4347, 18.00, 1.81, true) },
                { DecathlonEvent.LongJump, (0.14354, 220.0, 1.40, false) },     // cm
                { DecathlonEvent.ShotPut, (51.39, 1.50, 1.05, false) },         // m
                { DecathlonEvent.HighJump, (0.8465, 75.0, 1.42, false) },       // cm
                { DecathlonEvent.M400m, (1.53775, 82.00, 1.81, true) },
                { DecathlonEvent.M110mHurdles, (5.74352, 28.50, 1.92, true) },
                { DecathlonEvent.DiscusThrow, (12.91, 4.00, 1.10, false) },     // m
                { DecathlonEvent.PoleVault, (0.2797, 100.0, 1.35, false) },      // cm
                { DecathlonEvent.JavelinThrow, (10.14, 7.00, 1.08, false) },    // m
                { DecathlonEvent.M1500m, (0.03768, 480.00, 1.85, true) }
            };

        // -------------------------------------------------------------
        // World Athletics Heptathlon Scoring Coefficients (Women)
        // -------------------------------------------------------------
        private static readonly Dictionary<HeptathlonEvent, (double a, double b, double c, bool isTrack)> HeptathlonCoefficients =
            new Dictionary<HeptathlonEvent, (double, double, double, bool)>
            {
                { HeptathlonEvent.W100mHurdles, (9.23076, 26.70, 1.835, true) },
                { HeptathlonEvent.HighJump, (1.84523, 75.0, 1.348, false) },     // cm
                { HeptathlonEvent.ShotPut, (56.0211, 1.50, 1.05, false) },       // m
                { HeptathlonEvent.W200m, (4.99087, 42.50, 1.81, true) },
                { HeptathlonEvent.LongJump, (0.188807, 210.0, 1.41, false) },    // cm
                { HeptathlonEvent.JavelinThrow, (15.9803, 3.80, 1.04, false) },  // m
                { HeptathlonEvent.W800m, (0.11193, 254.00, 1.88, true) }
            };

        /// <summary>
        /// Calculates official World Athletics points for a Decathlon event performance.
        /// </summary>
        /// <param name="ev">Event type</param>
        /// <param name="measurement">Track time in seconds, Jump distance in meters, or Throw distance in meters</param>
        public static int CalculateDecathlonPoints(DecathlonEvent ev, double measurement)
        {
            var (a, b, c, isTrack) = DecathlonCoefficients[ev];

            double val = measurement;
            if (ev == DecathlonEvent.LongJump || ev == DecathlonEvent.HighJump || ev == DecathlonEvent.PoleVault)
            {
                val = measurement * 100.0; // Convert meters to centimeters for jumps
            }

            if (isTrack)
            {
                if (val >= b) return 0;
                double diff = b - val;
                return (int)Math.Floor(a * Math.Pow(diff, c));
            }
            else
            {
                if (val <= b) return 0;
                double diff = val - b;
                return (int)Math.Floor(a * Math.Pow(diff, c));
            }
        }

        /// <summary>
        /// Calculates official World Athletics points for a Heptathlon event performance.
        /// </summary>
        public static int CalculateHeptathlonPoints(HeptathlonEvent ev, double measurement)
        {
            var (a, b, c, isTrack) = HeptathlonCoefficients[ev];

            double val = measurement;
            if (ev == HeptathlonEvent.HighJump || ev == HeptathlonEvent.LongJump)
            {
                val = measurement * 100.0; // Convert meters to centimeters for jumps
            }

            if (isTrack)
            {
                if (val >= b) return 0;
                double diff = b - val;
                return (int)Math.Floor(a * Math.Pow(diff, c));
            }
            else
            {
                if (val <= b) return 0;
                double diff = val - b;
                return (int)Math.Floor(a * Math.Pow(diff, c));
            }
        }

        /// <summary>
        /// Universal resolver: maps any standard discipline name and gender to official World Athletics points.
        /// </summary>
        public static int CalculateDisciplinePoints(string disciplineName, double performance, bool isFemale = false)
        {
            if (string.IsNullOrEmpty(disciplineName) || performance <= 0.0) return 0;
            string norm = disciplineName.ToLowerInvariant().Trim();

            if (isFemale)
            {
                if (norm.Contains("100m h") || norm.Contains("100mh") || norm == "100h")
                    return CalculateHeptathlonPoints(HeptathlonEvent.W100mHurdles, performance);
                if (norm.Contains("high") || norm == "hj")
                    return CalculateHeptathlonPoints(HeptathlonEvent.HighJump, performance);
                if (norm.Contains("shot") || norm == "sp")
                    return CalculateHeptathlonPoints(HeptathlonEvent.ShotPut, performance);
                if (norm.Contains("200m") || norm == "200")
                    return CalculateHeptathlonPoints(HeptathlonEvent.W200m, performance);
                if (norm.Contains("long") || norm == "lj")
                    return CalculateHeptathlonPoints(HeptathlonEvent.LongJump, performance);
                if (norm.Contains("javelin") || norm == "jt")
                    return CalculateHeptathlonPoints(HeptathlonEvent.JavelinThrow, performance);
                if (norm.Contains("800m") || norm == "800")
                    return CalculateHeptathlonPoints(HeptathlonEvent.W800m, performance);
            }

            // Male or common decathlon table
            if (norm.Contains("100m") && !norm.Contains("h") || norm == "100")
                return CalculateDecathlonPoints(DecathlonEvent.M100m, performance);
            if (norm.Contains("long") || norm == "lj")
                return CalculateDecathlonPoints(DecathlonEvent.LongJump, performance);
            if (norm.Contains("shot") || norm == "sp")
                return CalculateDecathlonPoints(DecathlonEvent.ShotPut, performance);
            if (norm.Contains("high") || norm == "hj")
                return CalculateDecathlonPoints(DecathlonEvent.HighJump, performance);
            if (norm.Contains("400m") || norm == "400")
                return CalculateDecathlonPoints(DecathlonEvent.M400m, performance);
            if (norm.Contains("110m") || norm.Contains("110mh") || norm == "110h")
                return CalculateDecathlonPoints(DecathlonEvent.M110mHurdles, performance);
            if (norm.Contains("discus") || norm == "dt")
                return CalculateDecathlonPoints(DecathlonEvent.DiscusThrow, performance);
            if (norm.Contains("pole") || norm.Contains("vault") || norm == "pv")
                return CalculateDecathlonPoints(DecathlonEvent.PoleVault, performance);
            if (norm.Contains("javelin") || norm == "jt")
                return CalculateDecathlonPoints(DecathlonEvent.JavelinThrow, performance);
            if (norm.Contains("1500m") || norm == "1500")
                return CalculateDecathlonPoints(DecathlonEvent.M1500m, performance);

            return 0;
        }
    }
}

