using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Discus Throw 2.50m Circle Centrifugal Whip 4000 fps Camera Matrix.
    /// Simulates 4000 fps optical cameras embedded flush inside the 2.500m diameter white painted steel discus circle rim:
    /// Measures rotational turn pivot transition (0.22s double support lock), arm whip centrifugal acceleration (28.5 m/s²), and 0.1mm rim clearance.
    /// </summary>
    public class DiscusThrowCircleCentrifugalCameraMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct DiscusCircleReport
        {
            public float pivotTransitionSec;     // e.g. 0.22 s
            public float centrifugalAccelerationMps2;// e.g. 28.5 m/s²
            public float rimClearanceMarginMm;    // e.g. 14.0 mm inside circle
            public bool isTurnExecutionFlawless;
            public float highSpeedFrameRateFps;   // 4000.0 fps
            public string discusCircleTelemetry;
        }

        /// <summary>
        /// Pure static calculation of discus circle centrifugal camera tracking.
        /// </summary>
        public static DiscusCircleReport InspectDiscusCircle(
            float pivotSec = 0.22f,
            float accelMps2 = 28.5f,
            float marginMm = 14.0f)
        {
            bool legal = marginMm > 0.0f && pivotSec <= 0.26f;
            string telemetry = $"DISCUS CIRCLE CAM (4000 fps): Pivot: {pivotSec:F2}s | Centrifugal Accel: {accelMps2:F1} m/s² | Rim Margin: {marginMm:F1}mm [{(legal ? "PERFECT ROTATIONAL WHIP" : "ROTATIONAL COLLAPSE / FOUL")}]";

            return new DiscusCircleReport
            {
                pivotTransitionSec = pivotSec,
                centrifugalAccelerationMps2 = accelMps2,
                rimClearanceMarginMm = marginMm,
                isTurnExecutionFlawless = legal,
                highSpeedFrameRateFps = 4000.0f,
                discusCircleTelemetry = telemetry
            };
        }
    }
}
