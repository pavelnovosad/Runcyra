using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Dynamic Thunderstorm Supercell, Lightning Bolt & Track Thermal Steam Director.
    /// Simulates realistic stadium lightning flashes, speed-of-sound delayed thunder claps (t = d / 343 m/s),
    /// thermodynamic vapor steam rising as cold rain hits hot 35°C tartan, and lightning safety sirens.
    /// </summary>
    public class DynamicThunderstormLightningDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ThunderstormState
        {
            public float lightningFlashIntensity; // 0.0 to 3.5 (overexposing the scene for 0.08s)
            public float thunderDelaySeconds;     // Delay based on lightning strike distance
            public float thunderLoudnessDb;       // 85 to 125 dB
            public float tartanThermalSteamRate;  // Steam cloud rising from hot track
            public bool isRaceSuspensionSirenActive;// True if lightning within 3.0 km
            public string stormDiagnosticSummary;
        }

        /// <summary>
        /// Pure static calculation of thunderstorm dynamics and thermal steam generation.
        /// </summary>
        public static ThunderstormState EvaluateThunderstorm(
            float strikeDistanceKm,
            float trackSurfaceTempCelsius,
            float rainIntensityMmPerHour,
            float timeSinceFlashSec)
        {
            float distKm = Mathf.Max(0.2f, strikeDistanceKm);
            float distMeters = distKm * 1000f;

            // Speed of sound = 343 m/s
            float thunderDelay = distMeters / 343f;

            // Flash envelope (very sharp 80ms double-peak flash)
            float flash = 0f;
            if (timeSinceFlashSec >= 0f && timeSinceFlashSec <= 0.18f)
            {
                flash = Mathf.Sin((timeSinceFlashSec / 0.18f) * Mathf.PI * 2f) * 3.2f;
                flash = Mathf.Max(0f, flash);
            }

            // Thunder loudness decreases with distance
            float thunderDb = Mathf.Clamp(128f - (20f * Mathf.Log10(Mathf.Max(1f, distMeters / 100f))), 70f, 125f);

            // Thermal steam rate: maximum when cold rain (12-16°C) hits hot track (30-45°C)
            float tempDelta = Mathf.Max(0f, trackSurfaceTempCelsius - 16f);
            float steam = (rainIntensityMmPerHour > 5.0f && tempDelta > 8f)
                ? (tempDelta / 30f) * Mathf.Clamp01(rainIntensityMmPerHour / 20f)
                : 0.0f;

            // Race suspension safety rule: if lightning within 3.0 km
            bool siren = distKm <= 3.0f;

            string diag = siren
                ? $"⚠️ DANGER: Lightning {distKm:F1}km away (Thunder in {thunderDelay:F1}s). SAFETY SIREN TRIGGERED!"
                : $"Storm distant ({distKm:F1}km) | Steam Rate: {steam * 100:F0}% | Thunder in {thunderDelay:F1}s";

            return new ThunderstormState
            {
                lightningFlashIntensity = flash,
                thunderDelaySeconds = thunderDelay,
                thunderLoudnessDb = thunderDb,
                tartanThermalSteamRate = steam,
                isRaceSuspensionSirenActive = siren,
                stormDiagnosticSummary = diag
            };
        }
    }
}
