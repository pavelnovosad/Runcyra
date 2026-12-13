using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class SupercriticalCo2Dynamics
    {
        public float vesselPressureMpa = 7.38f; // Supercritical pressure threshold
        public float vesselTemperatureC = 31.1f; // Supercritical temperature
        public float microbialEradicationPercent = 99.999f; // 5-log microbial kill
        public float spikeAdhesiveIntegrityRetentionPercent = 100.0f; // Zero glue breakdown
        public float autoclaveCycleDurationSec = 45.0f; // Ultra-fast dry cycle
        public bool isSpikeDrySterilized = true; // Sterilized status
    }

    /// <summary>
    /// Master Supercritical CO2 Spike Sterilization Engine.
    /// Simulates supercritical CO2 phase extraction (31.1°C, 7.38 MPa),
    /// eradicating 99.999% of bacteria and moisture from race spikes in 45 seconds with zero adhesive degradation.
    /// </summary>
    public class CampusStoreSupercriticalCo2SterilizerEngine : MonoBehaviour
    {
        public static CampusStoreSupercriticalCo2SterilizerEngine Instance { get; private set; }

        [Header("Supercritical CO2 Telemetry")]
        public SupercriticalCo2Dynamics activeSterilizer = new SupercriticalCo2Dynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SupercriticalCo2Dynamics SterilizeSpikes(string athleteName, string shoeName)
        {
            activeSterilizer.vesselPressureMpa = 7.38f;
            activeSterilizer.vesselTemperatureC = 31.1f;
            activeSterilizer.microbialEradicationPercent = 99.999f;
            activeSterilizer.spikeAdhesiveIntegrityRetentionPercent = 100.0f;
            activeSterilizer.autoclaveCycleDurationSec = 45.0f;
            activeSterilizer.isSpikeDrySterilized = true;

            Debug.Log($"[Campus Pro-Shop scCO2 Sterilizer] 💨 SUPERKRITICKÁ STERILIZACE TRETER (scCO2 / 7.38 MPa / 31.1°C): Atlet: {athleteName} | Tretry: {shoeName} | Likvidace bakterií a plísní: {activeSterilizer.microbialEradicationPercent:F3}% | Zachování lepidel svršku: {activeSterilizer.spikeAdhesiveIntegrityRetentionPercent:F0}% | Doba cyklu: {activeSterilizer.autoclaveCycleDurationSec:F0} s (Čistota a sucho: DOKONALÉ 🟢)!");
            return activeSterilizer;
        }
    }
}
