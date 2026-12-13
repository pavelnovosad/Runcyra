using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class AthleteKinematicGaitReport
    {
        public float maxSprintVelocityKmh = 44.2f;
        public float stepFrequencyHz = 4.85f; // Cadence steps/sec
        public float strideLengthMeters = 2.48f;
        public float groundContactTimeMs = 84.0f; // Elite sprinters ~80-90 ms
        public float verticalCenterOfMassOscillationCm = 3.8f; // Minimal energy waste
        public float brakingToPropulsionRatio = 0.22f; // Low braking, explosive propulsion
    }

    /// <summary>
    /// Master Sports Science Laboratory Motion-Capture & Kinematic Gait Diagnostics Engine.
    /// Simulates 3D optoelectronic joint angle tracking, force-plate vector calculations,
    /// and stride efficiency telemetry on the high-speed instrumented laboratory treadmill.
    /// </summary>
    public class LaboratoryMocapDiagnosticEngine : MonoBehaviour
    {
        public static LaboratoryMocapDiagnosticEngine Instance { get; private set; }

        [Header("Instrumented Treadmill Telemetry")]
        public AthleteKinematicGaitReport latestGaitReport = new AthleteKinematicGaitReport();
        public bool isMocapTestRunning = false;

        [Header("3D Force Vector Components (Newtons)")]
        public float groundReactionForceFx_BrakingPropulsion = 0.0f;
        public float groundReactionForceFy_Mediolateral = 0.0f;
        public float groundReactionForceFz_Vertical = 0.0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public AthleteKinematicGaitReport RunMocapDiagnosticTest(float speedMps, float athleteWeightKg = 82.0f)
        {
            isMocapTestRunning = true;

            latestGaitReport.maxSprintVelocityKmh = speedMps * 3.6f;
            latestGaitReport.stepFrequencyHz = 4.2f + (speedMps * 0.06f);
            latestGaitReport.strideLengthMeters = speedMps / latestGaitReport.stepFrequencyHz;
            latestGaitReport.groundContactTimeMs = Mathf.Clamp(125.0f - (speedMps * 3.8f), 80.0f, 130.0f);
            latestGaitReport.verticalCenterOfMassOscillationCm = Mathf.Clamp(5.5f - (speedMps * 0.15f), 3.2f, 6.0f);
            latestGaitReport.brakingToPropulsionRatio = 0.20f;

            groundReactionForceFz_Vertical = athleteWeightKg * 9.81f * 4.8f;
            groundReactionForceFx_BrakingPropulsion = athleteWeightKg * 9.81f * 1.85f;

            Debug.Log($"[MocapDiagnostics] 🔬 Laboratorní test dokončen! Rychlost: {latestGaitReport.maxSprintVelocityKmh:F1} km/h | Contact time: {latestGaitReport.groundContactTimeMs:F1} ms | Kadence: {latestGaitReport.stepFrequencyHz:F2} Hz!");
            return latestGaitReport;
        }
    }
}
