using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class NanoCoatingThermalDynamics
    {
        public float nanoCoatingThicknessMicrons = 0.20f; // Fluoropolymer water/dirt repellent barrier
        public float surfaceWaterContactAngleDeg = 158.0f; // Ultra-hydrophobic lotus effect (> 150°)
        public float infraredWarmingChamberTempC = 42.0f; // Pre-warming chamber temp
        public float pebaFoamComplianceGainPercent = 12.5f; // Thermal resilience activation
        public bool isSpikeRaceReadyTreated = true; // Spike prep status
    }

    /// <summary>
    /// Master Ultrasonic Nano-Coating & Thermal Prep Engine.
    /// Simulates in-store ultrasonic fluoropolymer hydrophobic nano-mist sealing (158 deg water contact angle)
    /// and 42°C infrared chamber thermal conditioning for peak PEBA foam elasticity on race day.
    /// </summary>
    public class CampusStoreNanoCoatingThermalEngine : MonoBehaviour
    {
        public static CampusStoreNanoCoatingThermalEngine Instance { get; private set; }

        [Header("Nano-Coating & Thermal Telemetry")]
        public NanoCoatingThermalDynamics activePrep = new NanoCoatingThermalDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public NanoCoatingThermalDynamics TreatAndWarmSpikes(string athleteName, string spikeName)
        {
            activePrep.nanoCoatingThicknessMicrons = 0.20f;
            activePrep.surfaceWaterContactAngleDeg = 158.0f;
            activePrep.infraredWarmingChamberTempC = 42.0f;
            activePrep.pebaFoamComplianceGainPercent = 12.5f;
            activePrep.isSpikeRaceReadyTreated = true;

            Debug.Log($"[Campus Pro-Shop Nano-Coat & Thermal] ✨ ULTRAZVUKOVÝ HYDROFOBNÍ NANO-POVLAK A 42°C INFRA-PŘEDEHŘÁTÍ: Atlet: {athleteName} | Tretry: {spikeName} | Kontaktní úhel kapky vody: {activePrep.surfaceWaterContactAngleDeg:F0}° (Lotosový efekt) | Nárůst elasticity PEBA pěny před závodem: +{activePrep.pebaFoamComplianceGainPercent:F1}% (Závodní příprava: ZLATÁ 🟢)!");
            return activePrep;
        }
    }
}
