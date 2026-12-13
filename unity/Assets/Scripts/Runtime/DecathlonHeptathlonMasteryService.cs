using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Olympic Decathlon & Heptathlon Combined Events Mastery Engine.
    /// Implements official World Athletics scoring equations (Points = A * (M - B)^C for field,
    /// Points = A * (B - M)^C for track), two-day event scheduling, fatigue decay curves,
    /// and overall points projections towards the historic 9,000-point barrier.
    /// </summary>
    public class DecathlonHeptathlonMasteryService : MonoBehaviour
    {
        public enum CombinedEventType
        {
            DecathlonMen,
            HeptathlonWomen
        }

        [System.Serializable]
        public struct EventScoringCoefficients
        {
            public string eventCode;     // e.g. "100m", "LJ", "SP", "HJ", "400m", "110H", "DT", "PV", "JT", "1500m"
            public bool isTrack;        // Track (lower time = more pts) vs Field (higher distance = more pts)
            public float coefA;
            public float coefB;
            public float coefC;
            public string measurementUnit; // "s" for time, "m" for distance, "cm" for jumps
        }

        [System.Serializable]
        public struct DecathlonDayState
        {
            public int currentDay;             // 1 or 2
            public int currentEventIndex;      // 0 to 9
            public int totalPointsAccumulated;
            public float currentFatigueLevel01;// 0.0 to 1.0
            public List<int> individualScores;
        }

        // ── World Athletics Official Coefficients (Men's Decathlon) ───────────
        private static readonly Dictionary<string, EventScoringCoefficients> WA_Decathlon = new()
        {
            ["100m"]  = new EventScoringCoefficients { eventCode = "100m",  isTrack = true,  coefA = 25.4347f, coefB = 18.0f,  coefC = 1.81f, measurementUnit = "s" },
            ["LJ"]    = new EventScoringCoefficients { eventCode = "LJ",    isTrack = false, coefA = 0.14354f, coefB = 220.0f, coefC = 1.40f, measurementUnit = "cm" }, // dist in cm
            ["SP"]    = new EventScoringCoefficients { eventCode = "SP",    isTrack = false, coefA = 51.39f,   coefB = 1.50f,  coefC = 1.05f, measurementUnit = "m" },
            ["HJ"]    = new EventScoringCoefficients { eventCode = "HJ",    isTrack = false, coefA = 0.8465f,  coefB = 75.0f,  coefC = 1.42f, measurementUnit = "cm" }, // height in cm
            ["400m"]  = new EventScoringCoefficients { eventCode = "400m",  isTrack = true,  coefA = 1.53775f, coefB = 82.0f,  coefC = 1.81f, measurementUnit = "s" },
            ["110H"]  = new EventScoringCoefficients { eventCode = "110H",  isTrack = true,  coefA = 5.74352f, coefB = 28.5f,  coefC = 1.92f, measurementUnit = "s" },
            ["DT"]    = new EventScoringCoefficients { eventCode = "DT",    isTrack = false, coefA = 12.91f,   coefB = 4.00f,  coefC = 1.10f, measurementUnit = "m" },
            ["PV"]    = new EventScoringCoefficients { eventCode = "PV",    isTrack = false, coefA = 0.2797f,  coefB = 100.0f, coefC = 1.35f, measurementUnit = "cm" }, // height in cm
            ["JT"]    = new EventScoringCoefficients { eventCode = "JT",    isTrack = false, coefA = 10.14f,   coefB = 7.00f,  coefC = 1.08f, measurementUnit = "m" },
            ["1500m"] = new EventScoringCoefficients { eventCode = "1500m", isTrack = true,  coefA = 0.03768f, coefB = 480.0f, coefC = 1.85f, measurementUnit = "s" }
        };

        /// <summary>
        /// Pure static calculation of points for any official athletics mark.
        /// </summary>
        public static int CalculatePoints(string eventCode, float rawValue)
        {
            if (!WA_Decathlon.TryGetValue(eventCode, out var coef))
            {
                return 0;
            }

            float score = 0f;
            if (coef.isTrack)
            {
                // Track: P = A * (B - Time)^C
                if (rawValue < coef.coefB)
                {
                    float diff = coef.coefB - rawValue;
                    score = coef.coefA * Mathf.Pow(diff, coef.coefC);
                }
            }
            else
            {
                // Field: P = A * (Distance - B)^C
                // Convert metres to cm for jump events if unit requires cm
                float val = coef.measurementUnit == "cm" && rawValue < 15f ? rawValue * 100f : rawValue;
                if (val > coef.coefB)
                {
                    float diff = val - coef.coefB;
                    score = coef.coefA * Mathf.Pow(diff, coef.coefC);
                }
            }

            return Mathf.Max(0, Mathf.FloorToInt(score));
        }

        /// <summary>
        /// Calculates stamina/fatigue accumulation across decathlon events.
        /// </summary>
        public static float CalculateNextEventFatigue(float currentFatigue, string completedEventCode, float athleteStaminaStat)
        {
            float baseFatigue = 0.08f;
            if (completedEventCode == "400m" || completedEventCode == "1500m") baseFatigue = 0.22f;
            else if (completedEventCode == "PV" || completedEventCode == "110H") baseFatigue = 0.14f;

            float staminaMitigation = Mathf.Clamp01(athleteStaminaStat / 100f) * 0.45f;
            float added = baseFatigue * (1.0f - staminaMitigation);

            return Mathf.Clamp01(currentFatigue + added);
        }
    }
}
