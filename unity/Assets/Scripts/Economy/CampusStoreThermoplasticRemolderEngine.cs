using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class ThermoplasticRemolderDynamics
    {
        public float infraredHeaterTempC = 185.0f; // Carbon matrix glass transition temperature
        public float vacuumMembranePressureBar = 0.95f; // Deep vacuum conforming pressure
        public float anatomicalHeelCupFitPercent = 99.9f; // Custom mold fidelity
        public float thermoformingDurationSec = 42.0f; // Rapid custom molding
        public bool isPlateCustomRemolded = true; // Plate custom shaped
    }

    /// <summary>
    /// Master Carbon Thermoplastic Remolding Engine.
    /// Simulates dual infrared heating (185°C) and vacuum membrane molding (0.95 bar),
    /// custom-forming heel counter and arch camber to an exact 99.9% anatomical fit in 42 seconds.
    /// </summary>
    public class CampusStoreThermoplasticRemolderEngine : MonoBehaviour
    {
        public static CampusStoreThermoplasticRemolderEngine Instance { get; private set; }

        [Header("Thermoplastic Remolding Telemetry")]
        public ThermoplasticRemolderDynamics activeRemold = new ThermoplasticRemolderDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ThermoplasticRemolderDynamics RemoldPlateHeel(string athleteName, string spikeModel)
        {
            activeRemold.infraredHeaterTempC = 185.0f;
            activeRemold.vacuumMembranePressureBar = 0.95f;
            activeRemold.anatomicalHeelCupFitPercent = 99.9f;
            activeRemold.thermoformingDurationSec = 42.0f;
            activeRemold.isPlateCustomRemolded = true;

            Debug.Log($"[Campus Pro-Shop Carbon Thermoformer] ♨️ TERMOFORMOVÁNÍ KARBONOVÉ PODRÁŽKY A PATNÍ MISKY (185°C / 0.95 bar): Atlet: {athleteName} | Tretry: {spikeModel} | Přesnost otisku paty: {activeRemold.anatomicalHeelCupFitPercent:F1}% | Doba tvarování: {activeRemold.thermoformingDurationSec:F0} s (Individuální anatomický tvar: DOKONALÝ 🟢)!");
            return activeRemold;
        }
    }
}
