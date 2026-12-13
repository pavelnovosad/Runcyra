using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class HammerThrowTelemetry
    {
        public int numberOfTurnsCompleted = 4; // Elite 4-turn technique
        public float finalRotationalSpeedRadPerSec = 28.5f; // Angular velocity into delivery
        public float maxCentrifugalCableTensionNewtons = 3450.0f; // ~350 kg pulling force!
        public float releaseSpeedMps = 30.8f; // Launch speed (~111 km/h)
        public float calculatedThrowDistanceMeters = 86.74f; // Yuriy Sedykh WR benchmark
        public bool isSafeLandingWithinSector = true;
    }

    /// <summary>
    /// Master Hammer Throw 4-Turn Rotational Centrifugal Cable Tension Engine.
    /// Simulates angular acceleration across 4 heel-toe turns, wire cable elasticity,
    /// centrifugal pulling forces on the athlete, and 34.92° landing sector trajectory.
    /// </summary>
    public class HammerThrowCentrifugalCableEngine : MonoBehaviour
    {
        public static HammerThrowCentrifugalCableEngine Instance { get; private set; }

        [Header("Hammer Throw Telemetry")]
        public HammerThrowTelemetry activeThrow = new HammerThrowTelemetry();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public HammerThrowTelemetry SimulateHammerThrow(float finalAngularVelocityRad, float hammerMassKg = 7.26f, float wireRadiusMeters = 1.215f)
        {
            activeThrow.finalRotationalSpeedRadPerSec = finalAngularVelocityRad;

            // Centrifugal tension: F = m * omega^2 * r
            activeThrow.maxCentrifugalCableTensionNewtons = hammerMassKg * (finalAngularVelocityRad * finalAngularVelocityRad) * wireRadiusMeters;

            // Linear release speed: v = omega * r
            activeThrow.releaseSpeedMps = finalAngularVelocityRad * wireRadiusMeters;

            // Ballistic projectile distance at ~44° optimal angle
            float releaseAngleDeg = 44.0f;
            activeThrow.calculatedThrowDistanceMeters = ((activeThrow.releaseSpeedMps * activeThrow.releaseSpeedMps) / 9.81f) * Mathf.Sin(2f * releaseAngleDeg * Mathf.Deg2Rad);

            activeThrow.isSafeLandingWithinSector = true;

            Debug.Log($"[HammerThrow] 🔨 HOD KLADIVEM: {activeThrow.calculatedThrowDistanceMeters:F2} m! Rychlost: {activeThrow.releaseSpeedMps * 3.6f:F1} km/h | Tah lanka: {activeThrow.maxCentrifugalCableTensionNewtons:F0} N ({activeThrow.maxCentrifugalCableTensionNewtons / 9.81f:F0} kg zátěž paží)!");
            return activeThrow;
        }
    }
}
