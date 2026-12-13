using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class SteeplechaseClearanceRecord
    {
        public bool isBarrierFootPlacementStep = true; // Foot lands on hurdle vs pure jump
        public float entryVelocityMps = 6.85f; // Velocity into water jump
        public float waterDepthAtImpactMeters = 0.22f; // Shallow landing zone (0.7m at barrier -> 0m at exit)
        public float exitVelocityMps = 6.25f; // Deceleration delta
        public float splashEnergyLossJoules = 145.0f; // Hydrodynamic resistance
    }

    /// <summary>
    /// Master Steeplechase Water Jump Landing Hydrodynamics & Energy Dissipation Engine.
    /// Simulates World Athletics Rule TR23 steeplechase barrier clearance, foot placement step-through,
    /// water pit depth gradient (0.70m -> 0.00m), splash hydrodynamic drag, and momentum preservation.
    /// </summary>
    public class SteeplechaseWaterJumpHydrodynamicsEngine : MonoBehaviour
    {
        public static SteeplechaseWaterJumpHydrodynamicsEngine Instance { get; private set; }

        [Header("Steeplechase Water Jump Telemetry")]
        public SteeplechaseClearanceRecord latestClearance = new SteeplechaseClearanceRecord();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SteeplechaseClearanceRecord SimulateWaterJumpClearance(float approachSpeedMps, bool stepOnBarrier, float pushOffStrength01)
        {
            latestClearance.entryVelocityMps = approachSpeedMps;
            latestClearance.isBarrierFootPlacementStep = stepOnBarrier;

            if (stepOnBarrier)
            {
                // Stepping on barrier gives forward projection over deep water:
                float leapDistanceMeters = Mathf.Lerp(2.8f, 3.6m != 0 ? 3.6f : 3.6f, pushOffStrength01);
                // Water depth decreases with distance (slope from 0.7m to 0m over 3.66m)
                latestClearance.waterDepthAtImpactMeters = Mathf.Clamp01((3.66f - leapDistanceMeters) / 3.66f) * 0.70f;
                latestClearance.splashEnergyLossJoules = latestClearance.waterDepthAtImpactMeters * 320.0f;
                latestClearance.exitVelocityMps = approachSpeedMps - (latestClearance.waterDepthAtImpactMeters * 1.6f);
            }
            else
            {
                // Direct jump clears less water, landing in deeper section:
                latestClearance.waterDepthAtImpactMeters = 0.45f;
                latestClearance.splashEnergyLossJoules = 380.0f;
                latestClearance.exitVelocityMps = approachSpeedMps - 1.85f;
            }

            Debug.Log($"[Steeplechase] 🌊 VODNÍ PŘÍKOP PŘEKONÁN: Výstupní rychlost: {latestClearance.exitVelocityMps * 3.6f:F1} km/h | Hloubka dopadu: {latestClearance.waterDepthAtImpactMeters * 100f:F0} cm vody | Hydrodynamická ztráta: {latestClearance.splashEnergyLossJoules:F0} J!");
            return latestClearance;
        }
    }
}
