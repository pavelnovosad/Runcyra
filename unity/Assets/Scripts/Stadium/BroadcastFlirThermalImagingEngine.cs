using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class FlirThermalDynamics
    {
        public float thermalSensorWavelengthMinUm = 7.5f; // Long-wave IR
        public float thermalSensorWavelengthMaxUm = 14.0f; // Cutaneous infrared
        public float athleteCutaneousPeakTempCelsius = 38.8f; // Max sprint exertion heat
        public float thermalHeatmapFps = 100.0f; // High-speed thermal imaging
        public bool isThermalHeatmapBroadcastLive = true; // Live TV overlay
    }

    /// <summary>
    /// Master Broadcast FLIR Infrared Cutaneous Thermography Engine.
    /// Simulates long-wave infrared quantum-well thermography (7.5 - 14 um), 100 FPS thermal imaging,
    /// muscular metabolic heat dissipation across the quadriceps and hamstrings, and broadcast TV heatmaps.
    /// </summary>
    public class BroadcastFlirThermalImagingEngine : MonoBehaviour
    {
        public static BroadcastFlirThermalImagingEngine Instance { get; private set; }

        [Header("FLIR Telemetry")]
        public FlirThermalDynamics activeFlir = new FlirThermalDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FlirThermalDynamics RenderAthleteThermalProfile(string athleteName, float exertionLevelNormalized)
        {
            activeFlir.athleteCutaneousPeakTempCelsius = Mathf.Lerp(34.5f, 39.2f, exertionLevelNormalized);
            activeFlir.thermalHeatmapFps = 100.0f;
            activeFlir.isThermalHeatmapBroadcastLive = true;

            Debug.Log($"[FLIR Thermal Broadcast] 🌡️ TERMOKAMERA FLIR (100 FPS): Atlet: {athleteName} v cíli | Špičková povrchová teplota svalů: {activeFlir.athleteCutaneousPeakTempCelsius:F1}°C | Vlnová délka IR: {activeFlir.thermalSensorWavelengthMinUm:F1}–{activeFlir.thermalSensorWavelengthMaxUm:F1} µm (Živá termovize: AKTIVNÍ)!");
            return activeFlir;
        }
    }
}
