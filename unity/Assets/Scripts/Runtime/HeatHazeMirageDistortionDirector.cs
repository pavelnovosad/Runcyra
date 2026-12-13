using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Dynamic Heat Haze Mirage & Thermal Refraction Distortion Director.
    /// Simulates optical refractive index gradients (n = 1.0 + 0.000293 * P / (1 + 0.00366 * T))
    /// over scorching summer tracks (T_track > 32°C), creating authentic wavy shimmering along the straightaway.
    /// </summary>
    public class HeatHazeMirageDistortionDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct HeatHazeProfile
        {
            public float opticalDistortionStrength; // 0.0 to 1.0
            public float shimmerFrequencyHz;        // 3.5 to 12.0 Hz
            public float mirageReflectionHeightMeters;// 0.05m to 0.45m
            public float groundTempCelsius;
            public bool isMirageActive;
            public string mirageDiagnostic;
        }

        /// <summary>
        /// Pure static calculation of heat haze distortion parameters.
        /// </summary>
        public static HeatHazeProfile CalculateHeatHaze(
            float trackSurfaceTempCelsius,
            float ambientAirTempCelsius = 28f,
            float windSpeedMps = 1.2f)
        {
            float tempDelta = Mathf.Max(0f, trackSurfaceTempCelsius - ambientAirTempCelsius);
            bool active = trackSurfaceTempCelsius >= 32.0f && tempDelta >= 4.0f;

            float strength = 0f;
            float freq = 0f;
            float mirageHeight = 0f;

            if (active)
            {
                // Calm wind allows strong convective heat haze bubbles to form
                float windDamping = Mathf.Clamp(1.0f - (windSpeedMps / 8.0f), 0.25f, 1.0f);
                strength = Mathf.Clamp01((tempDelta / 22.0f) * windDamping);
                freq = 4.0f + (strength * 7.5f); // 4Hz to 11.5Hz shimmer
                mirageHeight = 0.08f + (strength * 0.32f);
            }

            string diag = active
                ? $"Active Heat Haze: Track {trackSurfaceTempCelsius:F0}°C (Air {ambientAirTempCelsius:F0}°C) | Distortion {strength * 100:F0}% @ {freq:F1}Hz"
                : $"Atmosphere Clear: Track {trackSurfaceTempCelsius:F0}°C | No optical mirage";

            return new HeatHazeProfile
            {
                opticalDistortionStrength = strength,
                shimmerFrequencyHz = freq,
                mirageReflectionHeightMeters = mirageHeight,
                groundTempCelsius = trackSurfaceTempCelsius,
                isMirageActive = active,
                mirageDiagnostic = diag
            };
        }
    }
}
