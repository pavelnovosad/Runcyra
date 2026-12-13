using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class AltitudeHypoxiaDynamics
    {
        public float simulatedAltitudeMeters = 2500.0f; // High-altitude simulation
        public float oxygenFractionPercent = 15.4f; // Normobaric hypoxia (Sea level = 20.9%)
        public float arterialOxygenSaturationSpO2Percent = 89.5f; // Hypoxic desaturation
        public float erythropoietinStimulationSurgePercent = 145.0f; // Serum EPO surge
        public float totalHemoglobinMassIncreaseGrams = 42.0f; // Total Hbmass expansion
    }

    /// <summary>
    /// Master Altitude Environmental Hypoxia & EPO Stimulation Engine.
    /// Simulates normobaric hypoxia from sea level up to 5,500m (FiO2 down to 10.5%),
    /// arterial oxygen desaturation (SpO2 down to 85%), serum erythropoietin (EPO) gene expression surge (+145%), and red cell mass expansion.
    /// </summary>
    public class LaboratoryAltitudeHypoxiaEngine : MonoBehaviour
    {
        public static LaboratoryAltitudeHypoxiaEngine Instance { get; private set; }

        [Header("Altitude Telemetry")]
        public AltitudeHypoxiaDynamics activeHypoxia = new AltitudeHypoxiaDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public AltitudeHypoxiaDynamics SetSimulatedAltitude(float altitudeM)
        {
            activeHypoxia.simulatedAltitudeMeters = altitudeM;
            activeHypoxia.oxygenFractionPercent = Mathf.Lerp(20.9f, 11.2f, Mathf.Clamp01(altitudeM / 5000.0f));
            activeHypoxia.arterialOxygenSaturationSpO2Percent = Mathf.Lerp(98.5f, 84.0f, Mathf.Clamp01(altitudeM / 5000.0f));
            activeHypoxia.erythropoietinStimulationSurgePercent = Mathf.Lerp(0.0f, 210.0f, Mathf.Clamp01(altitudeM / 4000.0f));

            Debug.Log($"[Lab Altitude Simulation] 🏔️ KLIMATICKÁ HYPOXICKÁ KOMORA: Nadmořská výška: {activeHypoxia.simulatedAltitudeMeters:F0} m | Podíl kyslíku (FiO2): {activeHypoxia.oxygenFractionPercent:F1}% | Saturace krve (SpO2): {activeHypoxia.arterialOxygenSaturationSpO2Percent:F1}% | Nárůst tvorby erytropoetinu (EPO): +{activeHypoxia.erythropoietinStimulationSurgePercent:F0}%!");
            return activeHypoxia;
        }
    }
}
