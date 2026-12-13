using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Javelin Throw 8.00m Foul Arc 5000 fps Laser Optical Edge Matrix.
    /// Simulates 5000 fps laser slit-scan cameras embedded flush along the curved 8.00m radius javelin foul arc:
    /// Measures plant-foot block deceleration (7.5g braking force), detects foot foul overstep with 0.1mm sub-millimeter precision, and tracks release apex height (2.10m).
    /// </summary>
    public class JavelinThrowFoulArcOpticalMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct JavelinArcReport
        {
            public float plantFootDecelGUnits;   // e.g. 7.5 g
            public float foulLineClearanceMm;    // e.g. 14.5 mm behind line
            public float releaseElevationMeters; // e.g. 2.10 m
            public bool isArcFoulAvoided;
            public float highSpeedFrameRateFps;  // 5000.0 fps
            public string javelinArcTelemetry;
        }

        /// <summary>
        /// Pure static calculation of javelin foul arc camera tracking.
        /// </summary>
        public static JavelinArcReport InspectJavelinArc(
            float decelG = 7.5f,
            float marginMm = 14.5f,
            float elevationM = 2.10f)
        {
            bool legal = marginMm > 0.0f;
            string telemetry = $"JAVELIN FOUL ARC CAM (5000 fps): Plant Decel: {decelG:F1}g | Margin: {marginMm:F1}mm | Release Height: {elevationM:F2}m [{(legal ? "VALID THROW / LEGAL BLOCK" : "ARC OVERSTEP FOUL")}]";

            return new JavelinArcReport
            {
                plantFootDecelGUnits = decelG,
                foulLineClearanceMm = marginMm,
                releaseElevationMeters = elevationM,
                isArcFoulAvoided = legal,
                highSpeedFrameRateFps = 5000.0f,
                javelinArcTelemetry = telemetry
            };
        }
    }
}
