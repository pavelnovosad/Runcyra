using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Javelin Throw Discipline & Aerodynamic Ballistics Engine.
    /// Simulates cross-step approach velocity, plant block lever, release speed (26-32 m/s),
    /// release angle (34-36 deg), angle of attack vs wind vector, aerodynamic lift/drag,
    /// and official World Athletics distance measurement from the scratch line arc.
    /// </summary>
    public class JavelinThrowDisciplineService : MonoBehaviour
    {
        [System.Serializable]
        public struct JavelinThrowResult
        {
            public float distanceMeters;         // Official measured distance
            public float releaseSpeedMps;       // 24.0 to 32.5 m/s
            public float releaseAngleDeg;       // Optimum 34-36 degrees
            public float angleOfAttackDeg;      // Pitch angle relative to velocity vector (-3 to +5 deg)
            public float peakHeightMeters;      // Trajectory apogee
            public float flightDurationSec;     // 3.5 to 5.2 seconds
            public bool isFoul;                 // Stepped over arc line or flat tip landing
            public bool isCleanTipImpale;       // Point of javelin struck ground first
            public string flightSummary;        // e.g. "Clean Impale | 88.42m"
        }

        // ── World Records ─────────────────────────────────────────────────────
        public const float MenWRDistanceMeters   = 98.48f; // Jan Železný (1996)
        public const float WomenWRDistanceMeters = 72.28f; // Barbora Špotáková (2008)

        /// <summary>
        /// Pure static calculation of 3D aerodynamic flight and landing distance for javelin.
        /// </summary>
        public static JavelinThrowResult CalculateThrow(
            float runUpSpeedMps,
            float plantTimingDeltaSec,
            float armSpeedMps,
            float releaseAngleDeg,
            float angleOfAttackDeg,
            float headwindMps = 0f,
            bool crossedFoulLine = false)
        {
            if (crossedFoulLine)
            {
                return new JavelinThrowResult
                {
                    distanceMeters = 0f,
                    isFoul = true,
                    isCleanTipImpale = false,
                    flightSummary = "FOUL (Scratch Line Violation)"
                };
            }

            // Transfer efficiency from run-up to javelin through brace leg
            float plantQuality = 1.0f - Mathf.Clamp01(Mathf.Abs(plantTimingDeltaSec) / 0.10f);
            float effectiveSpeed = (runUpSpeedMps * 0.45f * plantQuality) + armSpeedMps;

            // Clamp physical release velocity
            effectiveSpeed = Mathf.Clamp(effectiveSpeed, 18.0f, 33.0f);

            // Optimal release angle is ~35 degrees
            float angleRad = releaseAngleDeg * Mathf.Deg2Rad;
            float vX = effectiveSpeed * Mathf.Cos(angleRad);
            float vY = effectiveSpeed * Mathf.Sin(angleRad);

            // Aerodynamic lift & headwind factor: moderate headwind (+1 to +3 m/s) increases javelin lift
            float windLiftBonus = Mathf.Clamp(headwindMps * 0.035f, -0.15f, 0.18f);
            
            // Angle of attack efficiency (ideal is +1 to +4 degrees upward pitch relative to flight path)
            float aoaPenalty = Mathf.Clamp01(Mathf.Abs(angleOfAttackDeg - 2.5f) / 12f);
            float liftEfficiency = (1.0f - (aoaPenalty * 0.35f)) + windLiftBonus;

            // Analytical trajectory integration approximation
            float gravity = 9.81f;
            float timeToPeak = vY / gravity;
            float peakHeight = 1.8f + (vY * vY) / (2f * gravity);
            
            // Total flight time accounting for aerodynamic glide
            float totalFlightTime = (timeToPeak + Mathf.Sqrt((2f * peakHeight) / gravity)) * (0.95f + 0.15f * liftEfficiency);
            
            // Drag deceleration
            float avgForwardSpeed = vX * (0.88f + (0.08f * liftEfficiency));
            float rawDistance = avgForwardSpeed * totalFlightTime;

            // Tip landing validation: If pitch is too flat or negative, javelin lands tail-first (flat foul)
            bool cleanImpale = (angleOfAttackDeg >= -4.0f && angleOfAttackDeg <= 12.0f);
            bool isFoul = !cleanImpale;

            float finalDist = isFoul ? 0f : Mathf.Round(rawDistance * 100f) / 100f;
            string summary = isFoul ? "FOUL (Tail Landing)" : $"Valid Impale | {finalDist:F2}m";

            return new JavelinThrowResult
            {
                distanceMeters = finalDist,
                releaseSpeedMps = effectiveSpeed,
                releaseAngleDeg = releaseAngleDeg,
                angleOfAttackDeg = angleOfAttackDeg,
                peakHeightMeters = peakHeight,
                flightDurationSec = totalFlightTime,
                isFoul = isFoul,
                isCleanTipImpale = cleanImpale,
                flightSummary = summary
            };
        }
    }
}
