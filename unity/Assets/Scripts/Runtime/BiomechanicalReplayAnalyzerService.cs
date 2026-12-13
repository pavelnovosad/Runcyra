using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Post-Race Biomechanical Telemetry & Force Vector Analyzer.
    /// Computes ground reaction force (GRF) vectors (Fx horizontal propulsion, Fy vertical support),
    /// block clearance projection angle (optimal 42-45 deg), step length expansion curves,
    /// and generates Olympic-style TV slow-motion analytics overlays.
    /// </summary>
    public class BiomechanicalReplayAnalyzerService : MonoBehaviour
    {
        [System.Serializable]
        public struct StrideTelemetryPoint
        {
            public int stepIndex;
            public float trackDistanceMeters;
            public float stepLengthMeters;
            public float contactTimeMs;
            public float horizontalForceNewtons;
            public float verticalForceNewtons;
            public float resultantForceNewtons;
            public float forwardLeanAngleDeg;
        }

        [System.Serializable]
        public struct BiomechanicalRaceSummary
        {
            public float blockClearanceAngleDeg; // Optimal 42-45°
            public bool isOptimalBlockAngle;
            public float peakPropulsiveForceN;  // Elite sprinters ~1200-1600N
            public float averageStepLengthM;    // ~2.20 - 2.45m at top speed
            public float averageGroundContactMs;// ~85-110ms
            public float velocityEfficiency01;  // Kinetic transfer ratio
            public List<StrideTelemetryPoint> strideData;
            public string diagnosticReport;     // Ready-to-render broadcast feedback
        }

        /// <summary>
        /// Pure static analysis of running biomechanics from speed and stride inputs.
        /// </summary>
        public static BiomechanicalRaceSummary AnalyzeRaceTelemetry(
            float blockExitAngleDeg,
            float topSpeedMps,
            float totalDistanceM,
            int totalStepsTaken,
            float athleteMassKg = 78f)
        {
            float blockAngle = Mathf.Clamp(blockExitAngleDeg, 25f, 75f);
            bool optimalAngle = blockAngle >= 41.0f && blockAngle <= 46.0f;

            var strides = new List<StrideTelemetryPoint>();
            int steps = Mathf.Max(5, totalStepsTaken);
            float avgStepLen = totalDistanceM / steps;

            float currentDist = 0f;
            float maxHorizForce = 0f;

            for (int i = 1; i <= steps; i++)
            {
                float progress = i / (float)steps;
                
                // Stride length progression: starts shorter (~1.3m) and expands to ~2.4m
                float stepLen = Mathf.Lerp(1.25f, avgStepLen * 1.15f, Mathf.Pow(progress, 0.45f));
                currentDist += stepLen;

                // Contact time gets shorter as velocity increases (160ms -> 85ms)
                float gct = Mathf.Lerp(160f, 85f, progress);

                // Forces: peak propulsion in first 30m, support force stabilizes
                float horizForce = Mathf.Lerp(1480f, 420f, progress) * (athleteMassKg / 78f);
                float vertForce = (athleteMassKg * 9.81f * 2.8f) + (progress * 300f);
                float resultant = Mathf.Sqrt((horizForce * horizForce) + (vertForce * vertForce));

                if (horizForce > maxHorizForce) maxHorizForce = horizForce;

                // Body lean angle: 45° in drive phase -> 8° at top speed
                float lean = Mathf.Lerp(blockAngle, 7.5f, Mathf.Pow(progress, 0.35f));

                strides.Add(new StrideTelemetryPoint
                {
                    stepIndex = i,
                    trackDistanceMeters = Mathf.Min(totalDistanceM, currentDist),
                    stepLengthMeters = stepLen,
                    contactTimeMs = gct,
                    horizontalForceNewtons = horizForce,
                    verticalForceNewtons = vertForce,
                    resultantForceNewtons = resultant,
                    forwardLeanAngleDeg = lean
                });
            }

            string report = optimalAngle
                ? $"EXCELLENT DRIVE PHASE: Block angle {blockAngle:F1}° (Optimum). Peak horizontal thrust: {maxHorizForce:F0}N."
                : blockAngle > 46f
                    ? $"POOR DRIVE PHASE: Popped up too early ({blockAngle:F1}° vs 43° optimal). Lost ~0.08s acceleration."
                    : $"OVER-LEAN: Exit angle too low ({blockAngle:F1}°). Stumbled out of blocks.";

            return new BiomechanicalRaceSummary
            {
                blockClearanceAngleDeg = blockAngle,
                isOptimalBlockAngle = optimalAngle,
                peakPropulsiveForceN = maxHorizForce,
                averageStepLengthM = avgStepLen,
                averageGroundContactMs = 96.5f,
                velocityEfficiency01 = optimalAngle ? 0.96f : 0.88f,
                strideData = strides,
                diagnosticReport = report
            };
        }
    }
}
