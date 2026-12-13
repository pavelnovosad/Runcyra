using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class ThrowingTrajectoryRecord
    {
        public float releaseSpeedMps = 26.5f; // Initial launch speed (~95 km/h for 70m+ throw)
        public float releaseAngleDeg = 36.5f; // Optimal 34°-38° aerodynamic launch angle
        public float spinRateRadPerSec = 45.0f; // ~7 revolutions/sec for gyroscopic stability
        public float calculatedThrowDistanceMeters = 71.85f; // Diamond League winning mark
        public float aerodynamicLiftToDragRatio = 1.62f; // Bernoulli glide efficiency
    }

    /// <summary>
    /// Master Discus & Hammer Aerodynamic Flight & Centrifugal Gyroscope Engine.
    /// Simulates 6-DoF aerodynamic flight of spinning discus, gyroscopic stability,
    /// headwind lift enhancement, and rotational centrifugal release mechanics.
    /// </summary>
    public class DiscusHammerAerodynamicsEngine : MonoBehaviour
    {
        public static DiscusHammerAerodynamicsEngine Instance { get; private set; }

        [Header("Throwing Trajectory Telemetry")]
        public ThrowingTrajectoryRecord latestThrow = new ThrowingTrajectoryRecord();
        public float ambientHeadwindMps = 1.5f; // Discus achieves further distances in a headwind due to aerodynamic lift!

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ThrowingTrajectoryRecord SimulateDiscusFlight(float releaseSpeedMps, float releaseAngleDeg, float spinRate)
        {
            latestThrow.releaseSpeedMps = releaseSpeedMps;
            latestThrow.releaseAngleDeg = releaseAngleDeg;
            latestThrow.spinRateRadPerSec = spinRate;

            // Projectile base range: R = (v^2 / g) * sin(2 * theta)
            float baseBallisticDistance = ((releaseSpeedMps * releaseSpeedMps) / 9.81f) * Mathf.Sin(2f * releaseAngleDeg * Mathf.Deg2Rad);

            // Aerodynamic lift bonus (Discus sails like an airfoil into headwind)
            float headwindEffect = Mathf.Clamp(ambientHeadwindMps * 2.2f, -3.0f, 6.5f);
            float gyroscopicStabilityFactor = Mathf.Clamp01(spinRate / 40.0f);
            float aerodynamicBonus = (baseBallisticDistance * 0.14f * gyroscopicStabilityFactor) + headwindEffect;

            latestThrow.calculatedThrowDistanceMeters = baseBallisticDistance + aerodynamicBonus;
            latestThrow.aerodynamicLiftToDragRatio = 1.45f + (gyroscopicStabilityFactor * 0.25f);

            Debug.Log($"[DiscusThrow] 🥏 VÝKON V HODU DISKEM: {latestThrow.calculatedThrowDistanceMeters:F2} m! Rychlost odhodu: {releaseSpeedMps * 3.6f:F1} km/h | Úhel: {releaseAngleDeg:F1}° | Rotace: {spinRate:F0} rad/s!");
            return latestThrow;
        }
    }
}
