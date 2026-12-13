using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class TrackFrictionDynamics
    {
        public float vulcanizedRubberStaticFrictionMu = 1.28f; // Peak Mondo grip
        public float microDebrisClearancePercent = 99.4f; // Micro-grit extraction
        public float surfaceWaterFilmThicknessMicrons = 2.5f; // Zero hydroplaning
        public float sprintTurnoverEnergyReturnGainPercent = 8.5f; // High elasticity
    }

    /// <summary>
    /// Master Infield Track Sweeper & Mondo Surface Friction Maintenance Engine.
    /// Simulates pre-race motorized brush vacuuming and moisture extraction across all 8 lanes:
    /// maximizes static friction (mu = 1.28), eliminates loose debris, and optimizes spike pin bite.
    /// </summary>
    public class TrackSweeperFrictionMaintenanceEngine : MonoBehaviour
    {
        public static TrackSweeperFrictionMaintenanceEngine Instance { get; private set; }

        [Header("Track Maintenance Telemetry")]
        public TrackFrictionDynamics activeFriction = new TrackFrictionDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TrackFrictionDynamics PerformTrackMaintenance(bool isPostRainSession, int totalLanes)
        {
            activeFriction.microDebrisClearancePercent = 99.6f;
            activeFriction.vulcanizedRubberStaticFrictionMu = isPostRainSession ? 1.22f : 1.30f;
            activeFriction.surfaceWaterFilmThicknessMicrons = isPostRainSession ? 4.5f : 1.2f;
            activeFriction.sprintTurnoverEnergyReturnGainPercent = 9.2f;

            Debug.Log($"[Track Sweeper Realism] 🚜 ČIŠTĚNÍ A ÚDRŽBA TARTANU: Koeficient tření Mondo: µ = {activeFriction.vulcanizedRubberStaticFrictionMu:F2} | Čistota povrchu: {activeFriction.microDebrisClearancePercent:F1}% | Návrat elastické energie: +{activeFriction.sprintTurnoverEnergyReturnGainPercent:F1}%!");
            return activeFriction;
        }
    }
}
