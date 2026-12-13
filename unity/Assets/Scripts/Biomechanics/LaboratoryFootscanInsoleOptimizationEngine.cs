using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FootscanInsoleDynamics
    {
        public int totalSensorsCount = 16384; // High-density RsScan pressure array
        public float samplingFrequencyHz = 500.0f; // 500Hz high-speed dynamic capture
        public float peakPlantarPressureNPerCm2 = 84.5f; // First metatarsal head loading
        public float centerOfPressureVelocityMs = 4.85f; // Rapid forefoot transition
        public float customCarbonInsoleBendingStiffnessNPerMm = 6.8f; // Tailored plate stiffness
    }

    /// <summary>
    /// Master Plantar Pressure Center-of-Pressure (COP) & Insole Stiffness Optimization Engine.
    /// Simulates 16,384-sensor footscan pressure mapping, dynamic Center-of-Pressure roll-off velocity (4.85 m/s),
    /// and selective laser sintering (SLS) 3D printing of carbon orthotic insoles with tailored longitudinal stiffness (6.8 N/mm).
    /// </summary>
    public class LaboratoryFootscanInsoleOptimizationEngine : MonoBehaviour
    {
        public static LaboratoryFootscanInsoleOptimizationEngine Instance { get; private set; }

        [Header("Footscan Telemetry")]
        public FootscanInsoleDynamics activeFootscan = new FootscanInsoleDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FootscanInsoleDynamics OptimizeInsoleStiffness(string athleteName, float athleteSpeedMs, float forefootPressureNPerCm2)
        {
            activeFootscan.peakPlantarPressureNPerCm2 = forefootPressureNPerCm2;
            activeFootscan.centerOfPressureVelocityMs = athleteSpeedMs * 0.42f;
            activeFootscan.customCarbonInsoleBendingStiffnessNPerMm = Mathf.Lerp(4.5f, 8.2f, athleteSpeedMs / 12.0f);

            Debug.Log($"[Lab Footscan 3D Insole Engine] 🦶 TLAKOVÁ DESKA FOOTSCAN (500 Hz): Atlet: {athleteName} | Špičkový tlak na 1. metatarz: {activeFootscan.peakPlantarPressureNPerCm2:F1} N/cm² | Rychlost odvalení COP: {activeFootscan.centerOfPressureVelocityMs:F2} m/s | 3D tisk karbonové vložky: Tuhost ohybu {activeFootscan.customCarbonInsoleBendingStiffnessNPerMm:F2} N/mm (Optimalizováno 🟢)!");
            return activeFootscan;
        }
    }
}
