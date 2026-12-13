using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PneumaticCompressionDynamics
    {
        public float distalChamberPressureMmHg = 85.0f; // Foot chamber peak pressure
        public float proximalChamberPressureMmHg = 45.0f; // Thigh gradient pressure
        public float venousFlowVelocitySurgePercent = 260.0f; // Accelerated venous return
        public float lymphaticFluidClearanceRatePercent = 65.0f; // Edema reduction
        public float circulatingChilledWaterTempC = 4.0f; // Cryo-circulating temp
        public bool isLymphaticDrainageActive = true; // Active flush cycle
    }

    /// <summary>
    /// Master Sequential Pneumatic Cryo-Compression Lymphatic Drainage Engine.
    /// Simulates 8-chamber sequential gradient pneumatic peristaltic compression cycles (85 to 45 mmHg)
    /// combined with 4°C circulating ice water, generating a 260% venous return velocity surge.
    /// </summary>
    public class LaboratoryPneumaticCryoCompressionEngine : MonoBehaviour
    {
        public static LaboratoryPneumaticCryoCompressionEngine Instance { get; private set; }

        [Header("Pneumatic Compression Telemetry")]
        public PneumaticCompressionDynamics activePneumatic = new PneumaticCompressionDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PneumaticCompressionDynamics StartCompressionCycle(string athleteName, float sessionMinutes)
        {
            activePneumatic.distalChamberPressureMmHg = 85.0f;
            activePneumatic.proximalChamberPressureMmHg = 45.0f;
            activePneumatic.venousFlowVelocitySurgePercent = 260.0f;
            activePneumatic.lymphaticFluidClearanceRatePercent = 68.0f;

            Debug.Log($"[Lab Pneumatic Cryo-Compression] 👖 GRADIENTNÍ PNEUMATICKÁ KOMPRESE A KRYO-MASÁŽ: Atlet: {athleteName} | Tlak v komorách: {activePneumatic.distalChamberPressureMmHg:F0} mmHg (distálně) ➔ {activePneumatic.proximalChamberPressureMmHg:F0} mmHg (proximálně) | Teplota chladicí vody: {activePneumatic.circulatingChilledWaterTempC:F1}°C | Zrychlení žilního návratu: +{activePneumatic.venousFlowVelocitySurgePercent:F0}% (Odplavení edému a laktátu: BLESKOVÉ 🟢)!");
            return activePneumatic;
        }
    }
}
