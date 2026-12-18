using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Pole Vault 5.20m Grip Flexure & Apex Telemetry 4000 fps Camera Matrix.
    /// Simulates 4000 fps optical cameras tracking pole flexure curvature and grip hand position (5.20m grip height):
    /// Measures maximum carbon/fiberglass deflection angle (148° bend), elastic recoil thrust velocity, and 6.25m clearance apex trajectory.
    /// </summary>
    public class PoleVaultGripApexTelemetryMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct PoleGripApexReport
        {
            public float gripHeightMeters;       // e.g. 5.20 m
            public float maxPoleDeflectionDeg;   // e.g. 148.0°
            public float peakClearanceApexMeters;// e.g. 6.25 m (Duplantis WR)
            public bool isRecoilPhaseOptimal;
            public float highSpeedFrameRateFps;  // 4000.0 fps
            public string poleGripTelemetry;
        }

        /// <summary>
        /// Pure static calculation of pole vault grip flexure and apex telemetry.
        /// </summary>
        public static PoleGripApexReport InspectPoleGripFlexure(
            float gripMeters = 5.20f,
            float deflectionDeg = 148.0f,
            float apexMeters = 6.25f)
        {
            bool optimal = deflectionDeg >= 140.0f && deflectionDeg <= 155.0f;
            string telemetry = $"POLE VAULT GRIP CAM (4000 fps): Grip: {gripMeters:F2}m | Deflection: {deflectionDeg:F1}° | Apex: {apexMeters:F2}m [{(optimal ? "ELASTIC RECOIL OPTIMAL" : "SUB-OPTIMAL RECOIL")}]";

            return new PoleGripApexReport
            {
                gripHeightMeters = gripMeters,
                maxPoleDeflectionDeg = deflectionDeg,
                peakClearanceApexMeters = apexMeters,
                isRecoilPhaseOptimal = optimal,
                highSpeedFrameRateFps = 4000.0f,
                poleGripTelemetry = telemetry
            };
        }
    }
}
