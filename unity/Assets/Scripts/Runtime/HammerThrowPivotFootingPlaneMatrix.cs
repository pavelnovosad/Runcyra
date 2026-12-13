using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Hammer Throw Heel-Toe Pivot Plane 4000 fps Camera Matrix.
    /// Simulates 4000 fps cameras synchronized flush with the 2.135m diameter hammer throwing circle concrete rim:
    /// Measures heel-toe pivot phase transition speed (0.11s double-support lock), entry rotational axis tilt (42.5°), and zero rim overstep violations.
    /// </summary>
    public class HammerThrowPivotFootingPlaneMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct PivotPlaneReport
        {
            public float doubleSupportDurationSec;// e.g. 0.11 s
            public float rotationalAxisTiltDeg;   // e.g. 42.5°
            public float rimClearanceMarginMm;    // e.g. 18.5 mm inside circle
            public bool isTurnExecutionFlawless;
            public float highSpeedFrameRateFps;   // 4000.0 fps
            public string pivotPlaneTelemetry;
        }

        /// <summary>
        /// Pure static calculation of hammer throw pivot plane camera tracking.
        /// </summary>
        public static PivotPlaneReport InspectPivotPlane(
            float supportSec = 0.11f,
            float tiltDeg = 42.5f,
            float marginMm = 18.5f)
        {
            bool legal = marginMm > 0.0f && supportSec <= 0.15f;
            string telemetry = $"HAMMER PIVOT CAM (4000 fps): Double Support: {supportSec:F2}s | Axis Tilt: {tiltDeg:F1}° | Rim Margin: {marginMm:F1}mm [{(legal ? "PERFECT HEEL-TOE ROTATION" : "ROTATIONAL DRAG / FOUL")}]";

            return new PivotPlaneReport
            {
                doubleSupportDurationSec = supportSec,
                rotationalAxisTiltDeg = tiltDeg,
                rimClearanceMarginMm = marginMm,
                isTurnExecutionFlawless = legal,
                highSpeedFrameRateFps = 4000.0f,
                pivotPlaneTelemetry = telemetry
            };
        }
    }
}
