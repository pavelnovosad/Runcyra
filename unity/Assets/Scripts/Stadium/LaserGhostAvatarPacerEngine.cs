using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class GhostPacerTelemetry
    {
        public bool isGhostProjectorActive = true;
        public float ghostPacerTargetTimeSeconds = 9.58f; // Usain Bolt WR standard
        public float currentGhostPositionZ = 0.0f;
        public float playerDeltaMeters = 0.0f; // Positive = player leads ghost
        public string paceStatusDescription = "AHEAD OF WORLD RECORD";
    }

    /// <summary>
    /// Master Holographic Laser Ghost Pacer Projection & Telemetry Comparison Engine.
    /// Projects a 3D translucent holographic avatar running alongside the athlete,
    /// rendering live real-time split-second lead/lag differentials and WR benchmarks.
    /// </summary>
    public class LaserGhostAvatarPacerEngine : MonoBehaviour
    {
        public static LaserGhostAvatarPacerEngine Instance { get; private set; }

        [Header("Holographic Ghost Telemetry")]
        public GhostPacerTelemetry ghostTelemetry = new GhostPacerTelemetry();
        public float raceElapsedTimeSeconds = 0.0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public GhostPacerTelemetry UpdateGhostPacer(float elapsedTime, float playerZ)
        {
            raceElapsedTimeSeconds = elapsedTime;

            // Compute ghost position (assuming constant acceleration to top speed 12.2 m/s)
            float normalizedProgress = Mathf.Clamp01(elapsedTime / ghostTelemetry.ghostPacerTargetTimeSeconds);
            ghostTelemetry.currentGhostPositionZ = normalizedProgress * 100.0f; // 100m sprint

            ghostTelemetry.playerDeltaMeters = playerZ - ghostTelemetry.currentGhostPositionZ;

            if (ghostTelemetry.playerDeltaMeters > 0.05f)
            {
                ghostTelemetry.paceStatusDescription = $"🟢 NÁSKOK NA SVĚTOVÝ REKORD: +{ghostTelemetry.playerDeltaMeters:F2} m!";
            }
            else if (ghostTelemetry.playerDeltaMeters < -0.05f)
            {
                ghostTelemetry.paceStatusDescription = $"🔴 ZTRÁTA NA SVĚTOVÝ REKORD: {ghostTelemetry.playerDeltaMeters:F2} m";
            }
            else
            {
                ghostTelemetry.paceStatusDescription = "⚪ SHODNÉ TEMPO SE SVĚTOVÝM REKORDEM (0.00 m)";
            }

            return ghostTelemetry;
        }
    }
}
