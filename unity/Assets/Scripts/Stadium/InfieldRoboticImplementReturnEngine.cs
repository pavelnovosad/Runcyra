using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class InfieldRoverDynamics
    {
        public float roverTransitSpeedKmh = 14.5f; // Safe autonomous transit
        public float batteryStateOfChargePercent = 94.5f; // Lithium-ion telemetry
        public int implementsReturnedCount = 28; // Javelins, discuses, shot puts
        public float payloadCapacityKg = 45.0f; // Max carry weight
        public bool isCollisionAvoidanceActive = true; // Ultrasonic LiDAR safety
    }

    /// <summary>
    /// Master Dynamic Infield Implement Return Rover & Safety Telemetry Engine.
    /// Simulates autonomous navigation, track collision avoidance, payload mass sensing,
    /// and transit telemetry of electric implement return rovers during championship throwing finals.
    /// </summary>
    public class InfieldRoboticImplementReturnEngine : MonoBehaviour
    {
        public static InfieldRoboticImplementReturnEngine Instance { get; private set; }

        [Header("Rover Telemetry")]
        public InfieldRoverDynamics activeRover = new InfieldRoverDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public InfieldRoverDynamics DispatchReturnMission(string implementType, float throwDistanceM)
        {
            activeRover.implementsReturnedCount++;
            activeRover.roverTransitSpeedKmh = Mathf.Clamp(throwDistanceM / 5.0f, 6.0f, 18.5f);
            activeRover.batteryStateOfChargePercent = Mathf.Max(10.0f, activeRover.batteryStateOfChargePercent - 0.25f);
            activeRover.isCollisionAvoidanceActive = true;

            Debug.Log($"[Infield Rover Realism] 🤖 AUTONOMNÍ ELEKTRICKÝ VOZÍK NÁČINÍ: Vyzvednutí: {implementType} ({throwDistanceM:F1} m) | Rychlost přejezdu: {activeRover.roverTransitSpeedKmh:F1} km/h | Baterie: {activeRover.batteryStateOfChargePercent:F1}% (Bezpečnostní radar: AKTIVNÍ)!");
            return activeRover;
        }
    }
}
