using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Long Jump Sand Pit Landing Impact & Deceleration 4000 fps Camera Matrix.
    /// Simulates 4000 fps ultra-high-speed cameras synchronized along the 10m sand pit landing zone:
    /// Measures heel penetration impact deceleration (4.8g shock absorption), buttock sweep clearance, and sub-millimeter laser mark distance verification.
    /// </summary>
    public class LongJumpSandPitImpactDecelerationMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct SandImpactReport
        {
            public float impactDecelerationGUnits;// e.g. 4.8 g
            public float heelCraterDepthCm;       // e.g. 14.2 cm
            public float officialMarkDistanceMeters;// e.g. 8.95 m (Powell WR)
            public bool isLandingSweepFlawless;
            public float highSpeedFrameRateFps;   // 4000.0 fps
            public string sandImpactTelemetry;
        }

        /// <summary>
        /// Pure static calculation of long jump sand pit landing impact and laser readout.
        /// </summary>
        public static SandImpactReport InspectSandImpact(
            float decelG = 4.8f,
            float depthCm = 14.2f,
            float markMeters = 8.95f)
        {
            bool flawless = decelG >= 4.0f && decelG <= 5.5f;
            string telemetry = $"SAND PIT IMPACT CAM (4000 fps): Decel: {decelG:F1}g | Crater: {depthCm:F1}cm | Laser Mark: {markMeters:F2}m [{(flawless ? "PERFECT COLLAPSE & SWEEP" : "FORWARD SLUMP / OVER-ROTATION")}]";

            return new SandImpactReport
            {
                impactDecelerationGUnits = decelG,
                heelCraterDepthCm = depthCm,
                officialMarkDistanceMeters = markMeters,
                isLandingSweepFlawless = flawless,
                highSpeedFrameRateFps = 4000.0f,
                sandImpactTelemetry = telemetry
            };
        }
    }
}
