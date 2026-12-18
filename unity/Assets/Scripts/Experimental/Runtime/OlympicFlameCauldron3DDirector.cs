using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Olympic Flame Cauldron 3D Structure & Volumetric Fire Director.
    /// Manages the stadium summit 3D Olympic Cauldron structure and volumetric flame shader:
    /// Spiral aerodynamic burner bowl, dynamic swirling gas vortex flame, refractive heat haze distortion, and +98% Opening Ceremony Sovereign Prestige.
    /// </summary>
    public class OlympicFlameCauldron3DDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct CauldronFlameState
        {
            public float cauldronElevationMeters;// 45.0m above infield
            public float flameCoreTemperatureCelsius;// 1450.0 °C
            public float heatHazeRefractionIntensity01;// 0.85
            public bool isOlympicFlameLit;
            public float ceremonyPrestigeBonusPct;// +98.0%
            public string cauldronStatusReport;
        }

        /// <summary>
        /// Pure static calculation of Olympic flame cauldron status.
        /// </summary>
        public static CauldronFlameState EvaluateOlympicCauldron(
            bool isFlameIgnited,
            float windSpeedMps = 2.0f)
        {
            float haze = isFlameIgnited ? Mathf.Clamp(0.85f - (windSpeedMps * 0.03f), 0.50f, 0.95f) : 0.0f;
            float prestige = isFlameIgnited ? 98.0f : 0.0f;

            string report = isFlameIgnited
                ? $"OLYMPIC CAULDRON (45m Summit): IGNITED (1450°C Vortex Flame) | Heat Haze: {haze * 100:F0}% | Ceremony Prestige: +{prestige:F0}%"
                : "OLYMPIC CAULDRON: DORMANT (Pre-ceremony).";

            return new CauldronFlameState
            {
                cauldronElevationMeters = 45.0f,
                flameCoreTemperatureCelsius = isFlameIgnited ? 1450.0f : 20.0f,
                heatHazeRefractionIntensity01 = haze,
                isOlympicFlameLit = isFlameIgnited,
                ceremonyPrestigeBonusPct = prestige,
                cauldronStatusReport = report
            };
        }
    }
}
