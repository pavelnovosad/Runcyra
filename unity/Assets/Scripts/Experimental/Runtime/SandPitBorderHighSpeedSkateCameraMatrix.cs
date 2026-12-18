using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Sand Pit Border Motorized High-Speed Skate Camera Matrix (1000 fps).
    /// Simulates motorized ground skate cameras gliding parallel to the 10m long/triple jump sand pit:
    /// High-speed 12.0 m/s tracking of jumper touchdown, granular sand spray burst explosion, and laser optical tape measure mark alignment.
    /// </summary>
    public class SandPitBorderHighSpeedSkateCameraMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct SandPitSkateCameraReport
        {
            public float skateVelocityMps;       // 0 to 12.0 m/s
            public float sandPitLengthTrackedMeters;// 10.0m
            public bool isSandSprayExplosionLocked;
            public float highSpeedFrameRateFps;  // 1000.0 fps
            public string skateCameraTelemetry;
        }

        /// <summary>
        /// Pure static calculation of sand pit skate camera tracking.
        /// </summary>
        public static SandPitSkateCameraReport TrackSandLanding(
            float jumperEntrySpeedMps)
        {
            float speed = Mathf.Clamp(jumperEntrySpeedMps, 8.0f, 12.0f);

            string telemetry = $"SAND PIT SKATE CAM (10m Pit): Tracking @ {speed:F1} m/s | 1000 fps Ultra-Slow Motion [SAND SPRAY LOCKED]";

            return new SandPitSkateCameraReport
            {
                skateVelocityMps = speed,
                sandPitLengthTrackedMeters = 10.0f,
                isSandSprayExplosionLocked = true,
                highSpeedFrameRateFps = 1000.0f,
                skateCameraTelemetry = telemetry
            };
        }
    }
}
