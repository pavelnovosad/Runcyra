using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class SpikeCleaningDynamics
    {
        public float cavitationFrequencyKhz = 40.0f; // High-frequency ultrasonic sound wave
        public float tankTemperatureC = 55.0f; // Heated detergent temperature
        public float debrisRemovalEfficiencyPercent = 99.8f; // Track polyurethane cleaning
        public float threadFrictionTorqueNm = 1.8f; // Clean spike thread torque
        public float spikePinLongevityExtensionPercent = 65.0f; // Durability bonus
        public bool isSpikeUltrasonicCleaned = true; // Clean status
    }

    /// <summary>
    /// Master Ultrasonic Spike Cavitation Cleaning Engine.
    /// Simulates 40 kHz piezoceramic cavitation wash tank cleaning (55°C),
    /// dissolving compacted polyurethane track debris from spike pin threads (99.8% purity) in under 45 seconds.
    /// </summary>
    public class CampusStoreSpikeCleaningEngine : MonoBehaviour
    {
        public static CampusStoreSpikeCleaningEngine Instance { get; private set; }

        [Header("Spike Cleaning Telemetry")]
        public SpikeCleaningDynamics activeWash = new SpikeCleaningDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SpikeCleaningDynamics CleanSpikeThreads(string spikeModelName)
        {
            activeWash.cavitationFrequencyKhz = 40.0f;
            activeWash.tankTemperatureC = 55.0f;
            activeWash.debrisRemovalEfficiencyPercent = 99.8f;
            activeWash.threadFrictionTorqueNm = 1.8f;
            activeWash.isSpikeUltrasonicCleaned = true;

            Debug.Log($"[Campus Pro-Shop Ultrasonic Wash] 🫧 ULTRAZVUKOVÉ KAVITAČNÍ ČIŠTĚNÍ TRETER (40 kHz / 55°C): Tretry: {spikeModelName} | Účinnost odstranění tartanu ze závitů: {activeWash.debrisRemovalEfficiencyPercent:F1}% | Normalizovaný točivý moment: {activeWash.threadFrictionTorqueNm:F1} N·m | Prodloužení životnosti hřebů: +{activeWash.spikePinLongevityExtensionPercent:F0}% (Čistota závitů: 100% 🟢)!");
            return activeWash;
        }
    }
}
