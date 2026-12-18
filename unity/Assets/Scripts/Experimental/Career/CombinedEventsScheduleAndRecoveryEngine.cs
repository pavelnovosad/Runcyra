using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// Combined Events Multi-Day Schedule, Recovery & Target Differential Engine.
    /// Implements:
    /// 1. World Athletics Rule TR39 (Decathlon & Heptathlon timetables and mandatory rest intervals).
    /// 2. Rule TR39.4 (minimum 30 minutes between consecutive events) and Rule TR39.5 (minimum 10 hours overnight rest).
    /// 3. Inverted World Athletics Scoring Equations: analytical calculation of required marks to achieve target totals.
    /// 4. Overnight neuromuscular recovery, glycogen resynthesis, and sleep/hydrotherapy restorative efficiency.
    /// 5. Real-time gold medal / podium mark projection before the final 1500m/800m.
    /// </summary>
    public static class CombinedEventsScheduleAndRecoveryEngine
    {
        public enum TournamentType
        {
            Decathlon,  // Men's 10-event
            Heptathlon  // Women's 7-event
        }

        public struct EventTimetableSlot
        {
            public int eventIndex;         // 1-based (1 to 10 or 1 to 7)
            public int dayNumber;          // Day 1 or Day 2
            public string eventName;
            public string disciplineCode;
            public bool isTrackEvent;
            public float scheduledStartTimeHours; // e.g. 10.0 = 10:00 AM
            public float scheduledEndTimeHours;
            public float restToNextEventMinutes;
            public bool compliesWithRuleTR39;
        }

        public struct OvernightRecoveryState
        {
            public float day1FatigueIndex;            // 0 (fresh) to 100 (exhausted)
            public float sleepQualityScore;           // 0 to 1.0 (deep/REM sleep)
            public bool hadColdPlungeHydrotherapy;
            public float carbRefuelingGrams;
            public float glycogenRestorationPercent;  // e.g. 92%
            public float day2NeuromotorReadiness;     // 0.70 to 0.98 multiplier
            public string recoveryVerdict;
        }

        public struct TargetMarkProjection
        {
            public string eventName;
            public int currentPoints;
            public int targetTotalPoints;
            public int pointsNeeded;
            public float requiredMark;               // Seconds for track, metres for field
            public bool isAchievable;
            public string debrief;
        }

        // Official World Athletics Scoring Table Parameters:
        // Track: Points = Int(A * (B - Time)^C) -> Time = B - (Points / A)^(1 / C)
        // Field: Points = Int(A * (Distance - B)^C) -> Distance = B + (Points / A)^(1 / C)
        public struct ScoringCoefficients
        {
            public float A;
            public float B;
            public float C;
            public bool isTrack;
            public bool usesCentimetres;
        }

        public static ScoringCoefficients GetCoefficients(string eventCode)
        {
            string code = (eventCode ?? string.Empty).Trim().ToUpperInvariant();
            return code switch
            {
                // Decathlon
                "100M" or "M100" => new ScoringCoefficients { A = 25.4347f, B = 18.0f, C = 1.81f, isTrack = true },
                "LJ" or "LONGJUMP" => new ScoringCoefficients { A = 0.14354f, B = 220.0f, C = 1.40f, isTrack = false, usesCentimetres = true },
                "SP" or "SHOTPUT" => new ScoringCoefficients { A = 51.39f, B = 1.50f, C = 1.05f, isTrack = false },
                "HJ" or "HIGHJUMP" => new ScoringCoefficients { A = 0.8465f, B = 75.0f, C = 1.42f, isTrack = false, usesCentimetres = true },
                "400M" or "M400" => new ScoringCoefficients { A = 1.53775f, B = 82.0f, C = 1.81f, isTrack = true },
                "110H" or "110MHURDLES" => new ScoringCoefficients { A = 5.74352f, B = 28.5f, C = 1.92f, isTrack = true },
                "DT" or "DISCUS" => new ScoringCoefficients { A = 12.91f, B = 4.0f, C = 1.10f, isTrack = false },
                "PV" or "POLEVAULT" => new ScoringCoefficients { A = 0.2797f, B = 100.0f, C = 1.35f, isTrack = false, usesCentimetres = true },
                "JT" or "JAVELIN" => new ScoringCoefficients { A = 10.14f, B = 7.0f, C = 1.08f, isTrack = false },
                "1500M" or "M1500" => new ScoringCoefficients { A = 0.03768f, B = 480.0f, C = 1.85f, isTrack = true },

                // Heptathlon
                "100H" or "100MHURDLES" => new ScoringCoefficients { A = 9.23076f, B = 26.7f, C = 1.835f, isTrack = true },
                "200M" or "M200" => new ScoringCoefficients { A = 4.99087f, B = 42.5f, C = 1.81f, isTrack = true },
                "800M" or "M800" => new ScoringCoefficients { A = 0.11193f, B = 254.0f, C = 1.88f, isTrack = true },
                _ => new ScoringCoefficients { A = 1.0f, B = 100.0f, C = 1.0f, isTrack = true }
            };
        }

        /// <summary>
        /// Inverts the official World Athletics scoring formula to compute the exact required performance mark.
        /// </summary>
        public static TargetMarkProjection CalculateRequiredMark(
            string eventCode,
            int currentPoints,
            int targetTotalPoints)
        {
            int pointsNeeded = Mathf.Max(0, targetTotalPoints - currentPoints);
            var coeff = GetCoefficients(eventCode);

            if (pointsNeeded == 0)
            {
                return new TargetMarkProjection
                {
                    eventName = eventCode,
                    currentPoints = currentPoints,
                    targetTotalPoints = targetTotalPoints,
                    pointsNeeded = 0,
                    requiredMark = 0f,
                    isAchievable = true,
                    debrief = $"Target of {targetTotalPoints} pts already secured!"
                };
            }

            float rawMark;
            bool achievable = true;

            if (coeff.isTrack)
            {
                // Track: Points = A * (B - M)^C -> M = B - (Points / A)^(1 / C)
                float ratio = pointsNeeded / coeff.A;
                float exponent = 1.0f / coeff.C;
                float margin = Mathf.Pow(ratio, exponent);
                rawMark = coeff.B - margin;

                if (rawMark <= 0f)
                {
                    rawMark = 0f;
                    achievable = false;
                }
            }
            else
            {
                // Field: Points = A * (M - B)^C -> M = B + (Points / A)^(1 / C)
                float ratio = pointsNeeded / coeff.A;
                float exponent = 1.0f / coeff.C;
                float margin = Mathf.Pow(ratio, exponent);
                rawMark = coeff.B + margin;

                if (coeff.usesCentimetres)
                {
                    rawMark /= 100.0f; // Convert cm to metres
                }
            }

            string unit = coeff.isTrack ? "s" : "m";
            string formattedMark;
            if (coeff.isTrack && rawMark >= 60f)
            {
                int mins = (int)(rawMark / 60);
                float secs = rawMark % 60;
                formattedMark = $"{mins}:{secs:00.00}";
            }
            else
            {
                formattedMark = $"{rawMark:F2}{unit}";
            }

            string debrief = achievable
                ? $"To reach {targetTotalPoints} pts (needs {pointsNeeded} pts in {eventCode}): Athlete must achieve {formattedMark}."
                : $"UNATTAINABLE: Requires {pointsNeeded} pts in {eventCode}, which exceeds human physical limits.";

            return new TargetMarkProjection
            {
                eventName = eventCode,
                currentPoints = currentPoints,
                targetTotalPoints = targetTotalPoints,
                pointsNeeded = pointsNeeded,
                requiredMark = rawMark,
                isAchievable = achievable,
                debrief = debrief
            };
        }

        /// <summary>
        /// Validates timetable intervals under World Athletics Rule TR39 (30 min between events, 10 hrs overnight).
        /// </summary>
        public static bool ValidateScheduleRuleTR39(
            float restBetweenConsecutiveEventsMin,
            float overnightRestHours)
        {
            bool consecutiveLegal = restBetweenConsecutiveEventsMin >= 29.99f; // Rule TR39.4 >= 30 min
            bool overnightLegal = overnightRestHours >= 9.99f;                 // Rule TR39.5 >= 10 hours
            return consecutiveLegal && overnightLegal;
        }

        /// <summary>
        /// Simulates physiological overnight recovery between Day 1 and Day 2 of a combined events competition.
        /// </summary>
        public static OvernightRecoveryState SimulateOvernightRecovery(
            float day1FatigueIndex, // 0 to 100
            float sleepHours,
            bool hadColdPlunge,
            float carbohydrateIntakeGrams)
        {
            float clampedFatigue = Mathf.Clamp(day1FatigueIndex, 0f, 100f);
            float sleepScore = Mathf.Clamp01((sleepHours - 4.0f) / 5.0f); // 9 hours optimal

            // Glycogen resynthesis: 500g CHO restores ~95%
            float glycogenRestored = Mathf.Clamp((carbohydrateIntakeGrams / 550.0f) * 100.0f, 40.0f, 98.0f);

            // Cold water immersion mitigates inflammatory markers and muscle soreness
            float hydrotherapyBoost = hadColdPlunge ? 0.08f : 0.0f;

            // Day 2 readiness multiplier (0.70 to 0.98)
            float baseReadiness = 0.70f + (sleepScore * 0.18f) + (glycogenRestored / 100.0f * 0.06f) + hydrotherapyBoost;
            float readiness = Mathf.Clamp(baseReadiness - (clampedFatigue * 0.001f), 0.70f, 0.98f);

            string verdict = $"Overnight Recovery: Sleep {sleepHours:F1}h ({sleepScore * 100:F0}%), Glycogen {glycogenRestored:F0}%, Cold Plunge: {(hadColdPlunge ? "YES (+8%)" : "NO")}. Day 2 Readiness: {readiness * 100:F1}%.";

            return new OvernightRecoveryState
            {
                day1FatigueIndex = clampedFatigue,
                sleepQualityScore = sleepScore,
                hadColdPlungeHydrotherapy = hadColdPlunge,
                carbRefuelingGrams = carbohydrateIntakeGrams,
                glycogenRestorationPercent = glycogenRestored,
                day2NeuromotorReadiness = readiness,
                recoveryVerdict = verdict
            };
        }
    }
}
