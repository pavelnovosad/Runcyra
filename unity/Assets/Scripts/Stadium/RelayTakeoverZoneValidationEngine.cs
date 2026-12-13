using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class RelayZoneDynamics
    {
        public float takeoverZoneLengthM = 30.0f; // World Athletics 30m exchange zone
        public float batonExchangeSpeedMs = 11.4f; // Full stride velocity
        public float batonHandoverPositionM = 18.5f; // Relative to takeover zone entry
        public bool isBatonHandoffLegal = true; // Within 30m boundary
        public float opticalTrackingFps = 250.0f; // High-speed matrix tracking
    }

    /// <summary>
    /// Master Relay 30m Takeover Zone Handover Validation Engine.
    /// Simulates authentic 4x100m / 4x400m 30-meter takeover zone kinetics, high-speed optical baton tracking,
    /// and instant verification of legal baton exchange before the yellow boundary line.
    /// </summary>
    public class RelayTakeoverZoneValidationEngine : MonoBehaviour
    {
        public static RelayTakeoverZoneValidationEngine Instance { get; private set; }

        [Header("Relay Zone Telemetry")]
        public RelayZoneDynamics activeRelay = new RelayZoneDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public RelayZoneDynamics ValidateBatonHandoff(float handoverDistanceWithinZoneM, float incomingRunnerSpeedMs)
        {
            activeRelay.batonHandoverPositionM = handoverDistanceWithinZoneM;
            activeRelay.batonExchangeSpeedMs = incomingRunnerSpeedMs;
            activeRelay.isBatonHandoffLegal = (handoverDistanceWithinZoneM >= 0.0f) && (handoverDistanceWithinZoneM <= 30.0f);
            activeRelay.opticalTrackingFps = 250.0f;

            Debug.Log($"[Relay Takeover Zone Realism] 🎽 PŘEDÁVKA ŠTAFETY (30M PŘEDÁVACÍ ÚZEMÍ): Poloha předávky: {activeRelay.batonHandoverPositionM:F2} m / 30 m | Rychlost předávky: {activeRelay.batonExchangeSpeedMs * 3.6f:F1} km/h | Regulérnost předávky: {(activeRelay.isBatonHandoffLegal ? "PLATNÁ (V ÚZEMÍ)" : "DISKVALIFIKACE (MIMO ÚZEMÍ)")}!");
            return activeRelay;
        }
    }
}
