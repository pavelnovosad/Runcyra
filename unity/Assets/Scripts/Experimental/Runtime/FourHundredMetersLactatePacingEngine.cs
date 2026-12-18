using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 400m Sprint Pacing Strategy & 24 mmol/L Severe Lactate Acidosis Engine.
    /// Simulates Wayde van Niekerk 43.03s WR / Michael Johnson 43.18s biomechanical 4-quadrant model:
    /// Quadrant 1 (0-100m) Drive Phase, Quadrant 2 (100-200m) Float/Cruise, Quadrant 3 (200-300m) Re-acceleration,
    /// and Quadrant 4 (300-400m) Deceleration Resistance under 24 mmol/L blood acidosis.
    /// </summary>
    public class FourHundredMetersLactatePacingEngine : MonoBehaviour
    {
        [System.Serializable]
        public struct FourHundredPacingQuadrantState
        {
            public int quadrantIndex;            // 1 (0-100m), 2 (100-200m), 3 (200-300m), 4 (300-400m)
            public float quadrantSplitSec;       // e.g. 10.50s, 10.10s, 10.55s, 11.88s (Total: 43.03s)
            public float cumulativeTimeSec;      // e.g. 10.50s, 20.60s, 31.15s, 43.03s
            public float bloodLactateMmolPerLiter;// 1.5 -> 5.5 -> 14.5 -> 24.2 mmol/L
            public float neuromuscularFatiguePct;// 5% -> 18% -> 55% -> 96%
            public string quadrantStrategySummary;
        }

        /// <summary>
        /// Pure static calculation of 400m race progression through all 4 quadrants.
        /// </summary>
        public static FourHundredPacingQuadrantState CalculateQuadrantState(
            int quadrant,
            float athleteSpeedRating = 98.0f,
            float lactateToleranceRating = 95.0f)
        {
            int q = Mathf.Clamp(quadrant, 1, 4);

            float split;
            float cumTime;
            float lactate;
            float fatigue;
            string desc;

            switch (q)
            {
                case 1:
                    split = 10.52f;
                    cumTime = 10.52f;
                    lactate = 4.2f;
                    fatigue = 8.0f;
                    desc = "QUADRANT 1 (0-100m DRIVE): Explosive block clearance & drive to top velocity (10.52s).";
                    break;

                case 2:
                    split = 10.15f;
                    cumTime = 20.67f;
                    lactate = 9.8f;
                    fatigue = 22.0f;
                    desc = "QUADRANT 2 (100-200m FLOAT): High-cadence relaxed stride cruise (10.15s).";
                    break;

                case 3:
                    split = 10.58f;
                    cumTime = 31.25f;
                    lactate = 16.5f;
                    fatigue = 60.0f;
                    desc = "QUADRANT 3 (200-300m ATTACK): Curve attack & arm swing re-acceleration (10.58s).";
                    break;

                case 4:
                default:
                    split = 11.78f;
                    cumTime = 43.03f;
                    lactate = 24.2f;
                    fatigue = 96.0f;
                    desc = "QUADRANT 4 (300-400m HOMESTRETCH): Deceleration resistance under 24.2 mmol/L lactate (11.78s) -> FINISH 43.03s!";
                    break;
            }

            return new FourHundredPacingQuadrantState
            {
                quadrantIndex = q,
                quadrantSplitSec = split,
                cumulativeTimeSec = cumTime,
                bloodLactateMmolPerLiter = lactate,
                neuromuscularFatiguePct = fatigue,
                quadrantStrategySummary = desc
            };
        }
    }
}
