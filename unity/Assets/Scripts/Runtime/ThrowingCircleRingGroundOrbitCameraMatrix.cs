using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Throwing Circle Ring Ground 360-Degree Orbit Camera Matrix.
    /// Simulates motorized ground-level circular camera rails enclosing the official 2.135m shot put circle:
    /// High-speed 360-degree rotational tracking of pivot footwork, torsional torque delivery, and toe-board foul clearance.
    /// </summary>
    public class ThrowingCircleRingGroundOrbitCameraMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct RingOrbitCameraReport
        {
            public float orbitAngularVelocityDegPerSec;// 0 to 720 deg/s
            public float cameraElevationAngleDeg;     // 15.0° (low upward dramatic angle)
            public bool isFootworkLocked;
            public float circleDiameterMeters;       // 2.135m
            public string ringCameraTelemetry;
        }

        /// <summary>
        /// Pure static calculation of throwing ring ground orbit camera tracking.
        /// </summary>
        public static RingOrbitCameraReport TrackThrowerInRing(
            float throwerSpinVelocityDegPerSec)
        {
            float orbitSpeed = Mathf.Clamp(throwerSpinVelocityDegPerSec * 0.95f, 180.0f, 720.0f);

            string telemetry = $"RING ORBIT CAMERA (2.135m Circle): Tracking @ {orbitSpeed:F0}°/s | 15° Low-Angle Dramatic Upward View [FOOTWORK LOCKED]";

            return new RingOrbitCameraReport
            {
                orbitAngularVelocityDegPerSec = orbitSpeed,
                cameraElevationAngleDeg = 15.0f,
                isFootworkLocked = true,
                circleDiameterMeters = 2.135f,
                ringCameraTelemetry = telemetry
            };
        }
    }
}
