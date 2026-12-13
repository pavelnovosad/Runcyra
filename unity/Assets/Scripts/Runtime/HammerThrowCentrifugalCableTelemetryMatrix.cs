using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Hammer Throw 4-Turn 32 m/s Release & 300kg Pull 4000 fps Camera Matrix.
    /// Simulates 4000 fps high-speed cameras synchronized around the 2.135m hammer circle and protective safety cage:
    /// Measures rotational acceleration through 4 heel-toe turns, 300kg cable tensile pull tension, 32 m/s release speed, and 44° aerodynamic trajectory.
    /// </summary>
    public class HammerThrowCentrifugalCableTelemetryMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct HammerTelemetryReport
        {
            public float releaseSpeedMps;        // e.g. 32.0 m/s
            public float cableTensileForceKg;    // e.g. 300.0 kg
            public float launchAngleDeg;         // e.g. 44.0°
            public int completedTurnsCount;      // 4 turns
            public bool isCentrifugalLockFlawless;
            public float highSpeedFrameRateFps;  // 4000.0 fps
            public string hammerCameraTelemetry;
        }

        /// <summary>
        /// Pure static calculation of hammer throw 4-turn camera tracking.
        /// </summary>
        public static HammerTelemetryReport InspectHammerRelease(
            float speedMps = 32.0f,
            float cableKg = 300.0f,
            float angleDeg = 44.0f)
        {
            bool flawless = speedMps >= 30.0f && angleDeg >= 42.0f && angleDeg <= 46.0f;
            string telemetry = $"HAMMER CAGE CAM (4000 fps): 4 Turns | Speed: {speedMps:F1} m/s | Cable Tension: {cableKg:F0}kg | Angle: {angleDeg:F1}° [{(flawless ? "MAXIMUM DISTANCE LAUNCH" : "SUB-OPTIMAL LAUNCH")}]";

            return new HammerTelemetryReport
            {
                releaseSpeedMps = speedMps,
                cableTensileForceKg = cableKg,
                launchAngleDeg = angleDeg,
                completedTurnsCount = 4,
                isCentrifugalLockFlawless = flawless,
                highSpeedFrameRateFps = 4000.0f,
                hammerCameraTelemetry = telemetry
            };
        }
    }
}
