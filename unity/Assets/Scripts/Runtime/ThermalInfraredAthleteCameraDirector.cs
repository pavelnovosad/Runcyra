using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Thermal Infrared (FLIR) Heat Emission Camera Director.
    /// Simulates real-time metabolic heat thermography: Working muscle surface temperature (36.5°C to 39.8°C),
    /// FLIR false-color spectrum mapping (Violet -> Blue -> Green -> Orange -> White Hot), and 1800W metabolic dissipation.
    /// </summary>
    public class ThermalInfraredAthleteCameraDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ThermalInfraredFrameState
        {
            public float quadMuscleTemperatureCelsius; // e.g. 39.4°C
            public float calfMuscleTemperatureCelsius; // e.g. 39.1°C
            public float coreBodyTemperatureCelsius;   // e.g. 38.6°C
            public Color peakHeatEmissionColor;        // White Hot / Brilliant Orange
            public float metabolicHeatDissipationWatts;// 800W to 1850W
            public bool isThermalModeActive;
            public string thermographyDiagnostic;
        }

        /// <summary>
        /// Pure static evaluation of thermal heat emission and FLIR color mapping.
        /// </summary>
        public static ThermalInfraredFrameState EvaluateThermalState(
            float raceDurationSeconds,
            float currentVelocityMps,
            float ambientTempCelsius = 26.0f)
        {
            // Metabolic heat accumulates with sprint duration and speed
            float exertion01 = Mathf.Clamp01((currentVelocityMps / 12f) * (raceDurationSeconds / 10f));

            float quadTemp = Mathf.Lerp(36.5f, 39.8f, exertion01);
            float calfTemp = Mathf.Lerp(36.4f, 39.5f, exertion01);
            float coreTemp = Mathf.Lerp(37.0f, 38.8f, exertion01 * 0.85f);

            float heatWatts = Mathf.Lerp(850f, 1850f, exertion01);

            // FLIR color spectrum: High exertion -> White hot / Radiant Orange
            Color flirColor = quadTemp > 39.2f
                ? new Color(1.0f, 0.95f, 0.85f, 1.0f) // White Hot
                : (quadTemp > 38.2f
                    ? new Color(1.0f, 0.45f, 0.05f, 1.0f) // Radiant Orange
                    : new Color(0.1f, 0.85f, 0.35f, 1.0f)); // Moderate Green

            string diag = $"FLIR THERMAL: Quads {quadTemp:F1}°C | Calves {calfTemp:F1}°C | Heat Dissipation: {heatWatts:F0} W (FLIR: {flirColor})";

            return new ThermalInfraredFrameState
            {
                quadMuscleTemperatureCelsius = quadTemp,
                calfMuscleTemperatureCelsius = calfTemp,
                coreBodyTemperatureCelsius = coreTemp,
                peakHeatEmissionColor = flirColor,
                metabolicHeatDissipationWatts = heatWatts,
                isThermalModeActive = true,
                thermographyDiagnostic = diag
            };
        }
    }
}
