using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class AerogelInsulationDynamics
    {
        public float thermalConductivityKWmK = 0.014f; // Silica aerogel nanoporous rating
        public float trackSurfaceTempExtremeC = 60.0f; // Sun-baked Doha/Tokyo track surface
        public float isolatedInsoleTempC = 32.5f; // Athlete insole comfort temperature
        public float aerogelLayerMassGrams = 3.8f; // Ultra-lightweight barrier
        public float thermalBlisterPreventionPercent = 100.0f; // Blister protection
        public bool isAerogelBarrierActive = true; // Infiltration active
    }

    /// <summary>
    /// Master Aerogel Thermal Barrier Insole Infiltration Engine.
    /// Simulates nanoporous silica aerogel vacuum infiltration (k = 0.014 W/mK),
    /// shielding sprint spikes from 60°C track heat, stabilizing insole temperature at 32.5°C with only 3.8g mass penalty.
    /// </summary>
    public class CampusStoreAerogelInsulationEngine : MonoBehaviour
    {
        public static CampusStoreAerogelInsulationEngine Instance { get; private set; }

        [Header("Aerogel Insulation Telemetry")]
        public AerogelInsulationDynamics activeAerogel = new AerogelInsulationDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public AerogelInsulationDynamics InfiltrateAerogel(string athleteName, string spikeModel)
        {
            activeAerogel.thermalConductivityKWmK = 0.014f;
            activeAerogel.trackSurfaceTempExtremeC = 60.0f;
            activeAerogel.isolatedInsoleTempC = 32.5f;
            activeAerogel.aerogelLayerMassGrams = 3.8f;
            activeAerogel.thermalBlisterPreventionPercent = 100.0f;
            activeAerogel.isAerogelBarrierActive = true;

            Debug.Log($"[Campus Pro-Shop Aerogel Infiltration] 🧊 NANOPÓROZNÍ AEROGELOVÁ TEPELNÁ BARIÉRA (k=0.014 W/m·K): Atlet: {athleteName} | Tretry: {spikeModel} | Teplota dráhy: {activeAerogel.trackSurfaceTempExtremeC:F0}°C ➔ Teplota vložky: {activeAerogel.isolatedInsoleTempC:F1}°C | Hmotnost bariéry: pouhých {activeAerogel.aerogelLayerMassGrams:F1} g (Ochrana proti puchýřům: 100% 🟢)!");
            return activeAerogel;
        }
    }
}
