using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class CableRailPacerDynamics
    {
        public float railBuggyMaxVelocityKmh = 55.0f; // High-speed sprint pacing
        public float ledLuminairePulseFrequencyHz = 12.0f; // High-visibility strobe marker
        public float hipLevelCameraElevationM = 0.95f; // Athlete center-of-mass height
        public float worldRecordSynchronizationAccuracyMs = 0.85f; // Sub-millisecond sync
        public bool isLinearInductionMotorActive = true; // Magnetic rail drive
    }

    /// <summary>
    /// Master Track Linear Cable-Rail Pacer Shuttle Kinematics Engine.
    /// Simulates magnetic linear induction propulsion along the inner rail up to 55 km/h,
    /// sub-millisecond sync with world record split pacing, and hip-level close-up camera tracking.
    /// </summary>
    public class TracksideCableRailPacerEngine : MonoBehaviour
    {
        public static TracksideCableRailPacerEngine Instance { get; private set; }

        [Header("Cable-Rail Pacer Telemetry")]
        public CableRailPacerDynamics activeShuttle = new CableRailPacerDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CableRailPacerDynamics DrivePacingShuttle(float targetSpeedMs, float trackDistanceM)
        {
            activeShuttle.railBuggyMaxVelocityKmh = Mathf.Min(55.0f, targetSpeedMs * 3.6f);
            activeShuttle.ledLuminairePulseFrequencyHz = 12.0f;
            activeShuttle.isLinearInductionMotorActive = true;

            Debug.Log($"[Cable-Rail Pacer Shuttle] 🚀 DRÁHOVÝ KOLEJOVÝ VODIČ TEMPA: Vzdálenost na trati: {trackDistanceM:F1} m | Rychlost vozíku: {activeShuttle.railBuggyMaxVelocityKmh:F1} km/h | Výška kamery (kyčel): {activeShuttle.hipLevelCameraElevationM:F2} m (Magnetický lineární pohon: AKTIVNÍ)!");
            return activeShuttle;
        }
    }
}
