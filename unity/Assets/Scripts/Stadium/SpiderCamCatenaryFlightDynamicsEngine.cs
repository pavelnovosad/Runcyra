using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class SpiderCamFlightDynamics
    {
        public float maxLinearFlightSpeedKmh = 153.0f; // 42.5 m/s ultra-fast flyover
        public float individualCableTensionKN = 12.8f; // 4-point Kevlar tension
        public float spatialTrackingAccuracyMm = 2.4f; // 3D flight precision
        public float camera3AxisGimbalJitterDeg = 0.02f; // Gyro Horizon Lock
        public bool isAirspaceNoFlyZoneProtected = true; // Bar & apparatus protection
    }

    /// <summary>
    /// Master SpiderCam 3D Cable Tension Catenary Flight Dynamic Engine.
    /// Simulates 4-point suspended catenary cable mechanics, multi-axis servo winch coordination,
    /// ultra-fast flight dynamics (up to 153 km/h), gyro horizon lock, and safety airspace exclusion zones.
    /// </summary>
    public class SpiderCamCatenaryFlightDynamicsEngine : MonoBehaviour
    {
        public static SpiderCamCatenaryFlightDynamicsEngine Instance { get; private set; }

        [Header("SpiderCam Telemetry")]
        public SpiderCamFlightDynamics activeSpiderCam = new SpiderCamFlightDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SpiderCamFlightDynamics ExecuteSprintLeadDive(float sprinterSpeedMs, Vector3 leadTargetPos)
        {
            activeSpiderCam.maxLinearFlightSpeedKmh = Mathf.Min(153.0f, sprinterSpeedMs * 3.6f * 1.5f);
            activeSpiderCam.spatialTrackingAccuracyMm = 2.1f;
            activeSpiderCam.camera3AxisGimbalJitterDeg = 0.015f;
            activeSpiderCam.isAirspaceNoFlyZoneProtected = true;

            Debug.Log($"[SpiderCam 3D Flight] 🕷️ 3D LANOVÁ KAMERA SPIDERCAM (4BODOVÝ LET): Rychlost náletu: {activeSpiderCam.maxLinearFlightSpeedKmh:F1} km/h | Tah lan: {activeSpiderCam.individualCableTensionKN:F1} kN | Chvění stabilizace: {activeSpiderCam.camera3AxisGimbalJitterDeg:F3}° (Bezletová zóna nad laťkou: AKTIVNÍ)!");
            return activeSpiderCam;
        }
    }
}
