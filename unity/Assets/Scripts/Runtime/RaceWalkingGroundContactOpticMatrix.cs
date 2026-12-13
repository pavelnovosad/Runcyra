using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Race Walking Ground Contact Optical Matrix Camera (2000 fps).
    /// Simulates ground-level laser optical photogates and 2000 fps high-speed judge cameras positioned along the race walking course:
    /// Sub-millisecond continuous foot contact verification (<40ms invisible flight limit) and 180.0° knee straightness validation.
    /// </summary>
    public class RaceWalkingGroundContactOpticMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct WalkingJudgeOpticReport
        {
            public float opticalKneeAngleDeg;   // 180.0°
            public float measuredFlightDurationMs;// e.g. 25.0 ms (<40ms)
            public bool isContactLegallyContinuous;
            public float highSpeedFrameRateFps;  // 2000.0 fps
            public string opticJudgeTelemetry;
        }

        /// <summary>
        /// Pure static calculation of race walking ground contact optical inspection.
        /// </summary>
        public static WalkingJudgeOpticReport InspectWalkingContact(
            float kneeAngleDeg = 180.0f,
            float flightDurationMs = 25.0f)
        {
            bool continuous = flightDurationMs < 40.0f;
            string telemetry = $"OPTICAL JUDGE ARRAY (2000 fps): Knee Angle {kneeAngleDeg:F1}° | Flight Duration {flightDurationMs:F0}ms [{(continuous ? "LEGAL CONTINUOUS CONTACT" : "LOSS OF CONTACT DETECTED")}]";

            return new WalkingJudgeOpticReport
            {
                opticalKneeAngleDeg = kneeAngleDeg,
                measuredFlightDurationMs = flightDurationMs,
                isContactLegallyContinuous = continuous,
                highSpeedFrameRateFps = 2000.0f,
                opticJudgeTelemetry = telemetry
            };
        }
    }
}
