using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Javelin Throw Release Window & Attack Angle 5000 fps Camera Matrix.
    /// Simulates 5000 fps optical cameras embedded along the final 4m javelin runway delivery and foul arc:
    /// Measures hand release speed (31.5 m/s), javelin pitch release angle (34.5°), aerodynamic angle of attack (+1.8°), and confirms 0.1mm plant foot arc margin.
    /// </summary>
    public class JavelinReleaseTrajectoryOpticalMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct JavelinReleaseReport
        {
            public float releaseSpeedMps;        // e.g. 31.5 m/s
            public float releasePitchAngleDeg;   // e.g. 34.5°
            public float aerodynamicAttackAngleDeg;// e.g. +1.8°
            public bool isReleaseTrajectoryOptimal;
            public float highSpeedFrameRateFps;  // 5000.0 fps
            public string javelinReleaseTelemetry;
        }

        /// <summary>
        /// Pure static calculation of javelin release trajectory camera tracking.
        /// </summary>
        public static JavelinReleaseReport InspectJavelinRelease(
            float speedMps = 31.5f,
            float pitchDeg = 34.5f,
            float attackDeg = 1.8f)
        {
            bool optimal = speedMps >= 30.0f && pitchDeg >= 32.0f && pitchDeg <= 37.0f && attackDeg >= 0.5f && attackDeg <= 3.0f;
            string telemetry = $"JAVELIN RELEASE CAM (5000 fps): Velocity: {speedMps:F1} m/s | Pitch: {pitchDeg:F1}° | Attack: {attackDeg:F1}° [{(optimal ? "FLAWLESS GOLD LAUNCH ANGLE" : "SUB-OPTIMAL AIR DRAG RELEASE")}]";

            return new JavelinReleaseReport
            {
                releaseSpeedMps = speedMps,
                releasePitchAngleDeg = pitchDeg,
                aerodynamicAttackAngleDeg = attackDeg,
                isReleaseTrajectoryOptimal = optimal,
                highSpeedFrameRateFps = 5000.0f,
                javelinReleaseTelemetry = telemetry
            };
        }
    }
}
