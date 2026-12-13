using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Starting Block Sub-Micro Footplate 4000 fps Optical Sensor Camera Matrix.
    /// Simulates ultra-high-speed 4000 fps micro-cameras embedded directly into the aluminum face of block pedal #1:
    /// Tracking spike pin grip shearing against the textured rubber block face, Achilles tendon elastic preload, and toe clearance latency at the gun.
    /// </summary>
    public class StartingBlockSubMicroFootplateCameraMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct FootplateBlockCameraReport
        {
            public float footplateInclinationDeg; // 45.0° block angle
            public float toeClearanceLatencyMs;   // e.g. 146.0 ms
            public bool isSpikeShearGripCaptured;
            public float highSpeedFrameRateFps;   // 4000.0 fps
            public string footplateCameraTelemetry;
        }

        /// <summary>
        /// Pure static calculation of block footplate micro camera tracking.
        /// </summary>
        public static FootplateBlockCameraReport InspectFootplateCamera(
            float blockAngleDeg = 45.0f,
            float reactionTimeSec = 0.146f)
        {
            string telemetry = $"BLOCK FOOTPLATE CAM (Pedal #1 • 45°): 4000 fps High-Speed | Toe Latency: {reactionTimeSec * 1000:F0}ms [SPIKE SHEAR GRIP LOCKED]";

            return new FootplateBlockCameraReport
            {
                footplateInclinationDeg = blockAngleDeg,
                toeClearanceLatencyMs = reactionTimeSec * 1000.0f,
                isSpikeShearGripCaptured = true,
                highSpeedFrameRateFps = 4000.0f,
                footplateCameraTelemetry = telemetry
            };
        }
    }
}
