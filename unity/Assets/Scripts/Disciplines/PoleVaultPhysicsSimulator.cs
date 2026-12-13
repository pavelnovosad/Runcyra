using System;
using UnityEngine;

namespace RunCyra.Disciplines
{
    public enum PoleVaultPhase
    {
        RunwayApproach,      // 16-22 stride acceleration (speed ~9.5 - 10.2 m/s)
        PlantAndTakeoff,     // Box plant, active bottom arm drive, forward swing
        PoleBendInversion,   // C-shape pole bend, rock-back inversion, center of mass tuck
        PoleUncoilExtension, // Vertical unbending catapult, clearance fly-away, turn
        BarClearanceFlyaway  // Arching clearance over crossbar, landing on mat
    }

    /// <summary>
    /// Biomechanical and Structural Pole Vault Physics Simulator.
    /// Simulates Euler-Bernoulli elastic pole bending, kinetic-to-strain energy transfer,
    /// vaulter inversion timing, and crossbar clearance trajectory.
    /// </summary>
    [Serializable]
    public class PoleVaultPhysicsSimulator
    {
        [Header("Vaulter & Pole Characteristics")]
        public float vaulterMassKg = 79.0f;
        public float poleLengthMeters = 5.20f;
        public float gripHeightMeters = 5.05f;
        public float poleFlexRatingPounds = 205.0f; // e.g. UCS Spirit 205 lbs rating

        [Header("Live Vault Dynamics")]
        public PoleVaultPhase currentPhase = PoleVaultPhase.RunwayApproach;
        public float approachSpeedMps = 9.85f;
        public float poleBendAngleDeg = 0.0f;
        public float strainEnergyJoules = 0.0f;
        public float vaulterComHeightMeters = 1.10f;
        public float crossbarTargetHeightMeters = 6.20f;
        public bool isClearanceSuccessful = false;

        private const float Gravity = 9.80665f;

        /// <summary>
        /// Simulates the complete vault energy trajectory and calculates peak clearance height.
        /// </summary>
        /// <param name="takeoffSpeedMps">Speed at the box plant (m/s)</param>
        /// <param name="inversionTiming01">Accuracy of the vaulter's rock-back timing (0.0 to 1.0)</param>
        /// <param name="pushOffForceNewtons">Final arm push-off impulse off the pole tip</param>
        public float CalculateVaultClearance(float takeoffSpeedMps, float inversionTiming01, float pushOffForceNewtons)
        {
            approachSpeedMps = takeoffSpeedMps;

            // 1. Initial Kinetic Energy at Takeoff: Ek = 0.5 * m * v^2
            float initialKineticEnergy = 0.5f * vaulterMassKg * Mathf.Pow(takeoffSpeedMps, 2.0f);

            // Initial center of mass height (~1.15m at plant)
            float initialPotentialEnergy = vaulterMassKg * Gravity * 1.15f;

            // 2. Pole Elastic Strain Energy Storage (Conversion efficiency ~88-92%)
            float energyTransferEfficiency = Mathf.Lerp(0.75f, 0.93f, Mathf.Clamp01(inversionTiming01));
            strainEnergyJoules = initialKineticEnergy * energyTransferEfficiency;

            // Max pole deflection angle
            poleBendAngleDeg = Mathf.Lerp(30.0f, 115.0f, strainEnergyJoules / 3800.0f);

            // 3. Work done by vaulter during inversion and pull-turn (muscular work ~800 - 1400 J)
            float muscularWorkJoules = Mathf.Lerp(600.0f, 1350.0f, inversionTiming01) + (pushOffForceNewtons * 0.45f);

            // 4. Total Potential Energy at Apex: Ep_total = Ek_transfer + Ep_initial + W_muscle
            float totalPotentialEnergyAtApex = strainEnergyJoules + initialPotentialEnergy + muscularWorkJoules;

            // 5. Maximum Center of Mass Height: h = Ep / (m * g)
            vaulterComHeightMeters = totalPotentialEnergyAtApex / (vaulterMassKg * Gravity);

            // Theoretical bar clearance (effective bar clearance can exceed COM height by ~15-20cm due to bar drape arching)
            float barDrapeBonusMeters = 0.18f * Mathf.Clamp01(inversionTiming01);
            float maxClearableBarHeight = vaulterComHeightMeters + barDrapeBonusMeters;

            isClearanceSuccessful = maxClearableBarHeight >= crossbarTargetHeightMeters;

            return maxClearableBarHeight;
        }
    }
}
