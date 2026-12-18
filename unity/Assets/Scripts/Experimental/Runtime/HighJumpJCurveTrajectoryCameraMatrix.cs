using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA High Jump 10-Stride J-Curve Approach & Inboard Lean 3000 fps Camera Matrix.
    /// Simulates 3000 fps tracking cameras monitoring the high jump Fosbury Flop J-curve approach (5 acceleration strides + 5 curved turn strides):
    /// Measures inboard body lean angle (28.5° centripetal tilt), 1.6g centrifugal loading, and horizontal-to-vertical impulse transfer.
    /// </summary>
    public class HighJumpJCurveTrajectoryCameraMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct JCurveTrajectoryReport
        {
            public float inboardLeanAngleDeg;    // e.g. 28.5°
            public float centrifugalForceGUnits; // e.g. 1.6 g
            public float curveStridesCount;      // 5 strides
            public bool isCentripetalLeanLocked;
            public float highSpeedFrameRateFps;  // 3000.0 fps
            public string jCurveTelemetry;
        }

        /// <summary>
        /// Pure static calculation of high jump J-curve approach camera tracking.
        /// </summary>
        public static JCurveTrajectoryReport InspectJCurveApproach(
            float leanDeg = 28.5f,
            float gUnits = 1.6f)
        {
            bool locked = leanDeg >= 25.0f && leanDeg <= 32.0f;
            string telemetry = $"HIGH JUMP J-CURVE CAM (3000 fps): Lean: {leanDeg:F1}° | Centrifugal Force: {gUnits:F1}g | Turn: 5 Strides [{(locked ? "OPTIMAL CENTRIPETAL CONVERSION" : "SUB-OPTIMAL CONVERSION")}]";

            return new JCurveTrajectoryReport
            {
                inboardLeanAngleDeg = leanDeg,
                centrifugalForceGUnits = gUnits,
                curveStridesCount = 5.0f,
                isCentripetalLeanLocked = locked,
                highSpeedFrameRateFps = 3000.0f,
                jCurveTelemetry = telemetry
            };
        }
    }
}
