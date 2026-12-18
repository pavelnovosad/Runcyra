using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Triple Jump Step-Phase Runway Laser 5000 fps Camera Matrix.
    /// Simulates 5000 fps laser-synced cameras embedded at the 5m-8m middle step-phase zone of the triple jump runway:
    /// Measures second-phase horizontal speed conservation (9.2 m/s), landing impact ground reaction force (6.2g transfer), and precise foot flat angle.
    /// </summary>
    public class TripleJumpStepBoardLaserOpticalMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct StepPhaseReport
        {
            public float stepPhaseSpeedMps;       // e.g. 9.2 m/s
            public float groundReactionForceGUnits;// e.g. 6.2 g
            public float stepLengthMeters;        // e.g. 5.10 m
            public bool isStepPhaseOptimal;
            public float highSpeedFrameRateFps;   // 5000.0 fps
            public string stepPhaseTelemetry;
        }

        /// <summary>
        /// Pure static calculation of triple jump step phase camera tracking.
        /// </summary>
        public static StepPhaseReport InspectStepPhase(
            float speedMps = 9.2f,
            float forceG = 6.2f,
            float lengthM = 5.10f)
        {
            bool optimal = speedMps >= 8.8f && lengthM >= 4.80f;
            string telemetry = $"TRIPLE JUMP STEP CAM (5000 fps): Speed: {speedMps:F1} m/s | GRF: {forceG:F1}g | Step Length: {lengthM:F2}m [{(optimal ? "FLAWLESS STEP TRANSITION" : "SPEED COLLAPSE / OVER-ROTATION")}]";

            return new StepPhaseReport
            {
                stepPhaseSpeedMps = speedMps,
                groundReactionForceGUnits = forceG,
                stepLengthMeters = lengthM,
                isStepPhaseOptimal = optimal,
                highSpeedFrameRateFps = 5000.0f,
                stepPhaseTelemetry = telemetry
            };
        }
    }
}
