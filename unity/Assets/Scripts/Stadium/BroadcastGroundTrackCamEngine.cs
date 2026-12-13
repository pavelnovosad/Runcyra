using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class GroundTrackCamDynamics
    {
        public float buggyLinearVelocityMs = 13.8f; // Sprint tracking velocity
        public float upwardTiltAngleDeg = 15.0f; // Worm's-eye angle
        public float opticalClearanceAboveTrackMm = 45.0f; // Ultra-low clearance
        public float trackKerbGuidanceStabilityPercent = 99.8f; // Kerb-line magnetic guide
        public bool isSpikeStrideTrackingLocked = true; // Auto-tracking feet
    }

    /// <summary>
    /// Master Ground Track-Cam Low-Angle Cinematic Dynamics Engine.
    /// Simulates ultra-low-profile motorized carbon-fiber stealth camera buggies sliding along
    /// the inner track kerb line at up to 50 km/h: captures dramatic upward worm's-eye views of sprinting spikes.
    /// </summary>
    public class BroadcastGroundTrackCamEngine : MonoBehaviour
    {
        public static BroadcastGroundTrackCamEngine Instance { get; private set; }

        [Header("Ground Track-Cam Telemetry")]
        public GroundTrackCamDynamics activeTrackCam = new GroundTrackCamDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public GroundTrackCamDynamics TrackSprintingSpikes(float sprintersLeadSpeedMs)
        {
            activeTrackCam.buggyLinearVelocityMs = sprintersLeadSpeedMs;
            activeTrackCam.upwardTiltAngleDeg = 15.0f;
            activeTrackCam.opticalClearanceAboveTrackMm = 45.0f;
            activeTrackCam.isSpikeStrideTrackingLocked = true;

            Debug.Log($"[Ground Track-Cam Cinematic] 🐜 PŘÍZEMNÍ KAMEROVÝ VOZÍK (TRACK-CAM): Rychlost podél obrubníku: {activeTrackCam.buggyLinearVelocityMs * 3.6f:F1} km/h | Výška optiky nad dráhou: {activeTrackCam.opticalClearanceAboveTrackMm:F0} mm | Úhel pohledu zdola: {activeTrackCam.upwardTiltAngleDeg:F0}° (Sledování odrazů: UZAMČENO)!");
            return activeTrackCam;
        }
    }
}
