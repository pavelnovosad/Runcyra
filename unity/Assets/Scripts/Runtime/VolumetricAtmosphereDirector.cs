using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Volumetric Atmosphere, God-Rays & Anamorphic Lens Flare Director.
    /// Simulates Mie/Rayleigh atmospheric scattering, sunlight volumetric shafts,
    /// stadium floodlight cone beams with airborne motes, and broadcast anamorphic streaks.
    /// </summary>
    public class VolumetricAtmosphereDirector : MonoBehaviour
    {
        public enum LightingTimeOfDay
        {
            MorningDawn,
            MiddayClear,
            GoldenHourSunset,
            NightFloodlit
        }

        [System.Serializable]
        public struct VolumetricAuraSettings
        {
            public LightingTimeOfDay timeOfDay;
            public float godRayIntensity;        // 0.0 to 1.0 (peak at Golden Hour)
            public float volumetricFogDensity;  // 0.001 to 0.025
            public Color volumetricSunShaftColor;
            public float anamorphicStreakWidth; // Horizontal flare stretch
            public float airborneDustParticleRate;
            public float floodlightConeOpacity;
            public string atmospherePresetLabel;
        }

        /// <summary>
        /// Pure static calculation of volumetric lighting and god-ray parameters.
        /// </summary>
        public static VolumetricAuraSettings CalculateAtmosphere(
            LightingTimeOfDay timeOfDay,
            float weatherHumidity01,
            bool isRaining)
        {
            float godRays = 0.2f;
            float fog = 0.003f;
            Color sunColor;
            float anamorphic = 0.35f;
            float dustRate = 35f;
            float floodlight = 0.0f;
            string label;

            switch (timeOfDay)
            {
                case LightingTimeOfDay.GoldenHourSunset:
                    godRays = isRaining ? 0.40f : 0.92f;
                    fog = 0.008f + (weatherHumidity01 * 0.006f);
                    sunColor = new Color(1.0f, 0.65f, 0.28f, 1.0f); // Warm Gold
                    anamorphic = 0.85f;
                    dustRate = 60f;
                    floodlight = 0.25f;
                    label = "Golden Hour Sunset God-Rays (Cinematic)";
                    break;

                case LightingTimeOfDay.NightFloodlit:
                    godRays = 0.0f;
                    fog = 0.005f + (isRaining ? 0.012f : 0.002f);
                    sunColor = new Color(0.15f, 0.20f, 0.35f, 1.0f); // Cool Night Sky
                    anamorphic = 0.95f; // Intense flares from 2000W stadium floodlights
                    dustRate = 40f;
                    floodlight = isRaining ? 0.85f : 0.65f;
                    label = "Night Arena Floodlight Beams (Diamond League)";
                    break;

                case LightingTimeOfDay.MorningDawn:
                    godRays = 0.65f;
                    fog = 0.014f + (weatherHumidity01 * 0.008f); // Morning mist
                    sunColor = new Color(1.0f, 0.82f, 0.65f, 1.0f);
                    anamorphic = 0.45f;
                    dustRate = 25f;
                    floodlight = 0.0f;
                    label = "Morning Mist & Dawn Sunbeams";
                    break;

                case LightingTimeOfDay.MiddayClear:
                default:
                    godRays = 0.30f;
                    fog = 0.002f;
                    sunColor = new Color(1.0f, 0.98f, 0.92f, 1.0f);
                    anamorphic = 0.20f;
                    dustRate = 20f;
                    floodlight = 0.0f;
                    label = "High-Noon Crisp Daylight";
                    break;
            }

            return new VolumetricAuraSettings
            {
                timeOfDay = timeOfDay,
                godRayIntensity = godRays,
                volumetricFogDensity = fog,
                volumetricSunShaftColor = sunColor,
                anamorphicStreakWidth = anamorphic,
                airborneDustParticleRate = dustRate,
                floodlightConeOpacity = floodlight,
                atmospherePresetLabel = label
            };
        }
    }
}
