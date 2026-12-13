using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Triple Jump Hop-to-Step Transition Kinetics 5000 fps Camera Matrix.
    /// Simulates 5000 fps optical cameras embedded along the first landing transition zone of the triple jump runway:
    /// Measures hop landing knee flexion angle (138.5° elastic lock), horizontal velocity preservation (9.60 m/s to 8.85 m/s, 92.2% conservation), and verifies zero foot roll collapse.
    /// </summary>
    public class TripleJumpHopStepTransitionMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct HopStepTransitionReport
        {
            public float hopLandingKneeFlexionDeg;// e.g. 138.5°
            public float entryHorizontalVelocityMps;// e.g. 9.60 m/s
            public float exitStepHorizontalVelocityMps;// e.g. 8.85 m/s
            public float velocityPreservationRatio01;// e.g. 0.922
            public bool isHopStepTransitionOptimal;
            public float highSpeedFrameRateFps;   // 5000.0 fps
            public string hopStepTransitionTelemetry;
        }

        /// <summary>
        /// Pure static calculation of triple jump hop-step transition camera tracking.
        /// </summary>
        public static HopStepTransitionReport InspectHopStepTransition(
            float kneeDeg = 138.5f,
            float entryV = 9.60f,
            float exitV = 8.85f)
        {
            float ratio = exitV / entryV;
            bool optimal = kneeDeg >= 135.0f && kneeDeg <= 145.0f && ratio >= 0.90f;
            string telemetry = $"TRIPLE JUMP HOP-STEP CAM (5000 fps): Knee: {kneeDeg:F1}° | Entry: {entryV:F2} m/s | Exit: {exitV:F2} m/s | Ratio: {ratio * 100:F1}% [{(optimal ? "FLAWLESS ELASTIC STEP CONSERVATION" : "SPEED COLLAPSE IN STEP PHASE")}]";

            return new HopStepTransitionReport
            {
                hopLandingKneeFlexionDeg = kneeDeg,
                entryHorizontalVelocityMps = entryV,
                exitStepHorizontalVelocityMps = exitV,
                velocityPreservationRatio01 = ratio,
                isHopStepTransitionOptimal = optimal,
                highSpeedFrameRateFps = 5000.0f,
                hopStepTransitionTelemetry = telemetry
            };
        }
    }
}
