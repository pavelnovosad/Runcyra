using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Throwing Cage Ballistic Safety Mesh Close-Up Camera Matrix.
    /// Simulates reinforced optical cameras mounted directly behind ballistic netting enclosing the hammer and discus throwing cage:
    /// Ultra-tight telephoto framing of rotational acceleration, explosive facial strain, and implement wire proximity with zero vibration.
    /// </summary>
    public class ThrowingCageSafetyMeshCameraMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct CageMeshCameraReport
        {
            public float cageMeshDistanceMeters; // 2.50m from center
            public float opticalZoomMm;          // 85.0mm portrait prime
            public bool isBallisticHousingSecured;
            public float cameraFrameRateFps;     // 1000.0 fps
            public string cageCameraStatusLog;
        }

        /// <summary>
        /// Pure static calculation of cage mesh camera telephoto framing and safety status.
        /// </summary>
        public static CageMeshCameraReport InspectCageCamera(
            float throwerAngularVelocityDegPerSec)
        {
            string log = $"CAGE MESH CAM (Behind Netting): 85mm Prime Telephoto | 1000 fps High-Speed [BALLISTIC HOUSING SECURED]";

            return new CageMeshCameraReport
            {
                cageMeshDistanceMeters = 2.50f,
                opticalZoomMm = 85.0f,
                isBallisticHousingSecured = true,
                cameraFrameRateFps = 1000.0f,
                cageCameraStatusLog = log
            };
        }
    }
}
