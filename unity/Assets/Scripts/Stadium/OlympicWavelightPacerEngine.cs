using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    public enum WavelightPacingMode
    {
        WorldRecordPace,    // Green LED wave (Usain Bolt 9.58s / 43.9 km/h)
        OlympicStandard,    // Blue LED wave (10.00s Olympic qualifying mark)
        PersonalBestGhost   // Cyan LED wave (Player's current personal best)
    }

    /// <summary>
    /// Master In-Track LED Dynamic Pacing Light ("Wavelight") System.
    /// Simulates moving photonic LED wave pulses traveling along the inner rail curb
    /// at precise target velocities, visualizing distance leads/lags in real time.
    /// </summary>
    public class OlympicWavelightPacerEngine : MonoBehaviour
    {
        public static OlympicWavelightPacerEngine Instance { get; private set; }

        [Header("Active Wavelight Configuration")]
        public WavelightPacingMode pacingMode = WavelightPacingMode.WorldRecordPace;
        public float targetPacingVelocityMps = 10.438f; // 9.58s pace
        public float currentPacerTrackPositionZ = 0.0f;
        public bool isPacerActive = false;

        [Header("Live Delta Comparison")]
        public float runnerLeadLagDistanceMeters = 0.0f; // Positive = Ahead of pacer

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void StartPacer(WavelightPacingMode mode, float targetSpeed = 10.438f)
        {
            pacingMode = mode;
            targetPacingVelocityMps = targetSpeed;
            currentPacerTrackPositionZ = -42.0f; // Start line
            isPacerActive = true;
            Debug.Log($"[Wavelight] 🟢 Wavelight LED vodič aktivován: {mode} ({targetPacingVelocityMps * 3.6f:F1} km/h)!");
        }

        private void Update()
        {
            if (!isPacerActive) return;

            currentPacerTrackPositionZ += targetPacingVelocityMps * Time.deltaTime;

            if (currentPacerTrackPositionZ >= 45.0f) // Finish line reached
            {
                isPacerActive = false;
            }
        }

        public float UpdateRunnerOffset(float runnerZ)
        {
            runnerLeadLagDistanceMeters = runnerZ - currentPacerTrackPositionZ;
            return runnerLeadLagDistanceMeters;
        }
    }
}
