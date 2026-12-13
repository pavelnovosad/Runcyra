using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic Pole Vault Dynamic Carbon Flex & Kinetic-to-Elastic Energy Catapult Solver.
    /// Simulates Mondo Duplantis 6.25m WR physics: Approach kinetic energy (1/2 m v^2),
    /// pole composite flex strain (18.5 flex rating), peak stored elastic energy (3800 J to 4500 J),
    /// and recoil uncoil vertical catapult extension.
    /// </summary>
    public class PoleVaultDynamicBendingEnergySolver : MonoBehaviour
    {
        [System.Serializable]
        public struct PoleVaultEnergyState
        {
            public float approachVelocityMps;   // e.g. 9.85 m/s
            public float gripHeightMeters;       // e.g. 5.20m
            public float storedElasticEnergyJoules;// e.g. 3850 J
            public float maxPoleBendAngleDeg;    // e.g. 102.5°
            public float projectedApexClearanceMeters;// e.g. 6.25m
            public bool isBarCleared;
            public string vaultBiomechanicalReport;
        }

        /// <summary>
        /// Pure static calculation of pole vault energy conversion and bar clearance.
        /// </summary>
        public static PoleVaultEnergyState CalculateVaultEnergy(
            float approachSpeedMps,
            float barHeightMeters,
            float gripHeight = 5.20f,
            float poleFlexRating = 18.5f,
            float athleteMassKg = 79.0f)
        {
            // Kinetic energy at plant: E_k = 1/2 m v^2
            float kineticEnergy = 0.5f * athleteMassKg * (approachSpeedMps * approachSpeedMps);

            // Stored elastic energy (~88% conversion efficiency into composite carbon pole)
            float storedEnergy = kineticEnergy * 0.88f;

            // Maximum bend angle scales with stored energy and flex rating
            float bendAngle = Mathf.Clamp(75f + (storedEnergy / 4000f) * 35f, 60f, 115f);

            // Vertical recoil apex = grip height + (stored energy / (m * g)) * conversion factor
            float apex = (gripHeight - 0.40f) + (storedEnergy / (athleteMassKg * 9.81f)) * 0.45f;

            bool cleared = apex >= barHeightMeters;

            string report = cleared
                ? $"BAR CLEARED ({barHeightMeters:F2}m): Apex {apex:F2}m | Kinetic: {kineticEnergy:F0}J -> Stored Elastic: {storedEnergy:F0}J (Bend: {bendAngle:F1}°)"
                : $"FAILED ATTEMPT: Apex {apex:F2}m fell short of {barHeightMeters:F2}m bar!";

            return new PoleVaultEnergyState
            {
                approachVelocityMps = approachSpeedMps,
                gripHeightMeters = gripHeight,
                storedElasticEnergyJoules = storedEnergy,
                maxPoleBendAngleDeg = bendAngle,
                projectedApexClearanceMeters = apex,
                isBarCleared = cleared,
                vaultBiomechanicalReport = report
            };
        }
    }
}
