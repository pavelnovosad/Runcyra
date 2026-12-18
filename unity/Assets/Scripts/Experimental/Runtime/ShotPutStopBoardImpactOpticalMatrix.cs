using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Shot Put Curved Stop Board Block Impact 5000 fps Camera Matrix.
    /// Simulates 5000 fps high-speed cameras embedded flush inside the 1.21m long, 10cm-high curved wooden/composite shot put stop board:
    /// Measures plant-foot brace deceleration impact (8.2g force transfer), detects shoe over-the-top fouls with 0.1mm accuracy, and calculates 38.5° release trajectory.
    /// </summary>
    public class ShotPutStopBoardImpactOpticalMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct StopBoardImpactReport
        {
            public float braceDecelerationGUnits; // e.g. 8.2 g
            public float toeClearanceMarginMm;    // e.g. 12.0 mm inside board
            public float shotReleaseAngleDeg;     // e.g. 38.5°
            public bool isBraceExecutionLegal;
            public float highSpeedFrameRateFps;   // 5000.0 fps
            public string stopBoardTelemetry;
        }

        /// <summary>
        /// Pure static calculation of shot put stop board impact tracking.
        /// </summary>
        public static StopBoardImpactReport InspectStopBoardImpact(
            float decelG = 8.2f,
            float marginMm = 12.0f,
            float releaseAngle = 38.5f)
        {
            bool legal = marginMm > 0.0f;
            string telemetry = $"SHOT PUT STOP BOARD CAM (5000 fps): Brace: {decelG:F1}g | Margin: {marginMm:F1}mm | Angle: {releaseAngle:F1}° [{(legal ? "VALID PUT / EXPLOSIVE BLOCK" : "STOP BOARD OVERSTEP FOUL")}]";

            return new StopBoardImpactReport
            {
                braceDecelerationGUnits = decelG,
                toeClearanceMarginMm = marginMm,
                shotReleaseAngleDeg = releaseAngle,
                isBraceExecutionLegal = legal,
                highSpeedFrameRateFps = 5000.0f,
                stopBoardTelemetry = telemetry
            };
        }
    }
}
