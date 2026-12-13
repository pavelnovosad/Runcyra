using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class LaserGhostPacerDynamics
    {
        public float laserBeamLuminanceNits = 15000.0f; // High-visibility optical beam
        public float galvanometerTrackingSpeedMs = 50.0f; // High-speed beam steering
        public float worldRecordLeadLagDistanceM = -0.45f; // Split difference from WR
        public string activePacerMode = "World Record (WR Pace)"; // Dynamic avatar mode
        public bool isLaserPacerVisibleToSpectators = true; // High-intensity projection
    }

    /// <summary>
    /// Master Trackside Multi-Color Laser Ghost Pacer Projection Engine.
    /// Simulates galvanometer tri-color laser projection (520nm green / 450nm blue / 638nm red),
    /// casting dynamic split-pace avatars and world record lines directly on the synthetic track surface.
    /// </summary>
    public class TracksideLaserGhostPacerProjectionEngine : MonoBehaviour
    {
        public static TracksideLaserGhostPacerProjectionEngine Instance { get; private set; }

        [Header("Laser Pacer Telemetry")]
        public LaserGhostPacerDynamics activePacer = new LaserGhostPacerDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LaserGhostPacerDynamics ProjectTargetSplitLine(string pacerMode, float runnerDistM, float wrPacerDistM)
        {
            activePacer.activePacerMode = pacerMode;
            activePacer.worldRecordLeadLagDistanceM = runnerDistM - wrPacerDistM;
            activePacer.galvanometerTrackingSpeedMs = 45.0f;
            activePacer.isLaserPacerVisibleToSpectators = true;

            string leadStatus = activePacer.worldRecordLeadLagDistanceM >= 0.0f
                ? $"+{activePacer.worldRecordLeadLagDistanceM:F2} m (V NÁSKOKU PŘED REKORDEM 🟢)"
                : $"{activePacer.worldRecordLeadLagDistanceM:F2} m (ZA SVĚTOVÝM REKORDEM 🔴)";

            Debug.Log($"[Laser Ghost Pacer] ⚡ LASEROVÝ VODIČ TEMPA ({pacerMode}): Poloha běžce: {runnerDistM:F1} m | Odstup od rekordu: {leadStatus} | Jas laserového paprsku: {activePacer.laserBeamLuminanceNits:F0} nitů!");
            return activePacer;
        }
    }
}
