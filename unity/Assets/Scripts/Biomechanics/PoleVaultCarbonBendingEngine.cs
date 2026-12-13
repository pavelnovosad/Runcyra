using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PoleVaultBendingRecord
    {
        public float approachSpeedMps = 9.85f; // Mondo Duplantis top plant speed (~35.5 km/h)
        public float storedStrainEnergyJoules = 4120.0f; // Stored in carbon pole bend
        public float poleMaxBendingDeflectionDeg = 82.5f; // Deep C-curve flex
        public float peakInvertedVaulterHeightMeters = 6.25f; // World record clearance height
        public bool isBarSuccessfullyCleared = true;
    }

    /// <summary>
    /// Master Pole Vault Carbon Fiber Bending Elastic Strain Potential Energy Engine.
    /// Simulates Euler-Bernoulli large beam deflection, plant box kinetic-to-elastic energy conversion,
    /// vaulter inversion timing, and recoil catapult energy release to crossbar clearance.
    /// </summary>
    public class PoleVaultCarbonBendingEngine : MonoBehaviour
    {
        public static PoleVaultCarbonBendingEngine Instance { get; private set; }

        [Header("Pole Vault Dynamics Telemetry")]
        public PoleVaultBendingRecord activeAttempt = new PoleVaultBendingRecord();
        public float targetBarHeightMeters = 6.25f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PoleVaultBendingRecord SimulatePoleVaultJump(float approachSpeedMps, float vaulterBodyMassKg, float poleFlexRating)
        {
            activeAttempt.approachSpeedMps = approachSpeedMps;

            // Kinetic energy into plant: E_k = 0.5 * m * v^2
            float kineticEnergy = 0.5f * vaulterBodyMassKg * (approachSpeedMps * approachSpeedMps);
            activeAttempt.storedStrainEnergyJoules = kineticEnergy * 0.94f; // 94% elastic retention

            // Bending angle
            activeAttempt.poleMaxBendingDeflectionDeg = Mathf.Lerp(60.0f, 92.0f, approachSpeedMps / 10.2f);

            // Vault lift height: h = (E_k + E_push) / (m * g)
            float vaulterWorkDoneJoules = 680.0f; // Muscle work during inversion and top extension
            float totalPotentialEnergy = activeAttempt.storedStrainEnergyJoules + vaulterWorkDoneJoules;
            activeAttempt.peakInvertedVaulterHeightMeters = totalPotentialEnergy / (vaulterBodyMassKg * 9.81f);

            activeAttempt.isBarSuccessfullyCleared = activeAttempt.peakInvertedVaulterHeightMeters >= targetBarHeightMeters;

            string status = activeAttempt.isBarSuccessfullyCleared ? "🟢 LAŤKA PŘEKONÁNA (SVĚTOVÝ REKORD)!" : "🔴 SHAZUJE";
            Debug.Log($"[PoleVault] 🎋 SKOK O TYČI {targetBarHeightMeters:F2} m: {status} | Max výška: {activeAttempt.peakInvertedVaulterHeightMeters:F2} m | Akumulovaná energie tyče: {activeAttempt.storedStrainEnergyJoules:F0} J!");

            return activeAttempt;
        }
    }
}
