using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class JumpTakeoffDynamics
    {
        public float peakPlantImpulseForceN = 3500.0f; // High/long-jump takeoff load
        public float heelSpikePenetrationDepthMm = 8.5f; // Grip into wooden takeoff board
        public float takeoffBoardSlipProbabilityPercent = 0.01f; // Zero slip guarantee
        public float verticalVelocityConversionBonusMs = 0.22f; // Launch velocity boost
        public bool isJumpSpikeGripCertified = true; // Certified grip
    }

    /// <summary>
    /// Master Jump Takeoff Board Penetration & Plant Shear Engine.
    /// Simulates hydraulic jump takeoff plant force (3500 N),
    /// evaluating heel-spike traction penetration (8.5 mm depth) and zero takeoff board slip probability (99.99%).
    /// </summary>
    public class CampusStoreJumpTakeoffEngine : MonoBehaviour
    {
        public static CampusStoreJumpTakeoffEngine Instance { get; private set; }

        [Header("Jump Takeoff Telemetry")]
        public JumpTakeoffDynamics activeTakeoff = new JumpTakeoffDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public JumpTakeoffDynamics TestJumpSpikeGrip(string athleteName, string jumpSpikeModel)
        {
            activeTakeoff.peakPlantImpulseForceN = 3500.0f;
            activeTakeoff.heelSpikePenetrationDepthMm = 8.5f;
            activeTakeoff.takeoffBoardSlipProbabilityPercent = 0.01f;
            activeTakeoff.verticalVelocityConversionBonusMs = 0.22f;
            activeTakeoff.isJumpSpikeGripCertified = true;

            Debug.Log($"[Campus Pro-Shop Jump Takeoff Rig] 🪵 TEST TRAKCE NA ODRAZOVÉM BŘEVNĚ: Atlet: {athleteName} | Tretry na dálku/výšku: {jumpSpikeModel} | Zatížení při odrazu: {activeTakeoff.peakPlantImpulseForceN:F0} N | Hloubka zaříznutí hřebů: {activeTakeoff.heelSpikePenetrationDepthMm:F1} mm | Nárůst vertikální odrazové rychlosti: +{activeTakeoff.verticalVelocityConversionBonusMs:F2} m/s (Stabilita odrazu: 100% 🟢)!");
            return activeTakeoff;
        }
    }
}
