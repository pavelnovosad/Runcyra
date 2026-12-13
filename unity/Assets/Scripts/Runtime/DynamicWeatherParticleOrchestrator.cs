using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Dynamic Weather & Atmospheric Particle Orchestrator.
    /// Manages URP camera lens water droplet distortion, breath condensation vapor puffs
    /// synchronized with real-time breathing cadence and heart rate, and starting block debris bursts.
    /// </summary>
    public class DynamicWeatherParticleOrchestrator : MonoBehaviour
    {
        [System.Serializable]
        public struct WeatherVfxParameters
        {
            public float cameraLensWetness01;    // Screen droplet density
            public float dropletDripSpeed;       // Rain slide velocity
            public bool isBreathVaporActive;     // True if temperature <= 12°C
            public float breathPuffScale;        // Cloud size scaling with exertion
            public float breathFrequencyHz;      // Breaths per second (0.4Hz to 1.1Hz)
            public int blockDebrisParticleCount; // Tartan sparks/rubber chips on start
            public Color atmosphereTint;         // Ambient color filter
            public string vfxPresetSummary;
        }

        /// <summary>
        /// Pure static calculation of particle and shader parameters based on environmental conditions.
        /// </summary>
        public static WeatherVfxParameters CalculateVfxState(
            string weatherCondition,
            float temperatureCelsius,
            float athleteHeartRateBpm,
            float runningSpeedMps)
        {
            string w = (weatherCondition ?? "clear").ToLowerInvariant();
            bool isRain = w.Contains("rain") || w.Contains("storm") || w.Contains("wet");
            bool isCold = temperatureCelsius <= 12.0f || w.Contains("cold") || w.Contains("snow");

            float lensWetness = isRain ? 0.85f : 0.0f;
            float dripSpeed = isRain ? 1.4f : 0.0f;

            // Breathing frequency scales from 24 breaths/min (0.4 Hz) to 66 breaths/min (1.1 Hz) at max heart rate
            float hrNorm = Mathf.Clamp01((athleteHeartRateBpm - 100f) / 90f);
            float breathHz = 0.40f + (hrNorm * 0.70f);

            // Breath vapor cloud size grows with exertion and speed
            float vaporScale = isCold ? (0.6f + (hrNorm * 0.8f)) : 0f;

            // Block explosion debris count
            int debrisCount = Mathf.RoundToInt(25 + (runningSpeedMps * 6f));

            Color tint = isRain
                ? new Color(0.65f, 0.75f, 0.85f, 1.0f)
                : isCold
                    ? new Color(0.80f, 0.88f, 0.98f, 1.0f)
                    : new Color(1.0f, 0.98f, 0.92f, 1.0f);

            return new WeatherVfxParameters
            {
                cameraLensWetness01 = lensWetness,
                dropletDripSpeed = dripSpeed,
                isBreathVaporActive = isCold,
                breathPuffScale = vaporScale,
                breathFrequencyHz = breathHz,
                blockDebrisParticleCount = debrisCount,
                atmosphereTint = tint,
                vfxPresetSummary = $"VFX [{weatherCondition}]: Lens={lensWetness:F1} | Vapor={(isCold ? "Active" : "Off")} | Breath={breathHz * 60:F0} BPM"
            };
        }
    }
}
