using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    public enum TrackWeatherCondition
    {
        DryStandard,     // Standard dry Mondo Tartan (Roughness 0.50)
        WetPostRain,     // Glossy wet track with reflective sheen (Roughness 0.18, Specular boost)
        ActiveRainstorm, // Wet track + active falling rain droplets + spike water spray
        HotNoonHaze      // Dry track with heat shimmer
    }

    /// <summary>
    /// Controls dynamic track surface wetness, puddle reflections,
    /// particle rain ripples, and sprint spike water kickbacks.
    /// </summary>
    public class DynamicTrackWeatherSurface : MonoBehaviour
    {
        [Header("Track Material Reference")]
        public Material trackMaterial;
        public Renderer trackRenderer;

        [Header("Weather Condition")]
        public TrackWeatherCondition currentWeather = TrackWeatherCondition.DryStandard;

        [Header("Rain & VFX References")]
        public ParticleSystem rainParticles;
        public ParticleSystem spikeWaterSprayParticles;

        private MaterialPropertyBlock _propBlock;

        private void Awake()
        {
            _propBlock = new MaterialPropertyBlock();
        }

        private void Start()
        {
            ApplyWeather(currentWeather);
        }

        public void ApplyWeather(TrackWeatherCondition weather)
        {
            currentWeather = weather;

            float roughness = 0.50f;
            float metallic = 0.0f;
            Color wetTint = Color.white;

            switch (weather)
            {
                case TrackWeatherCondition.DryStandard:
                    roughness = 0.50f;
                    metallic = 0.0f;
                    wetTint = Color.white;
                    if (rainParticles != null) rainParticles.Stop();
                    break;

                case TrackWeatherCondition.WetPostRain:
                    roughness = 0.16f; // High gloss specular reflection
                    metallic = 0.15f;
                    wetTint = new Color(0.85f, 0.85f, 0.90f);
                    if (rainParticles != null) rainParticles.Stop();
                    break;

                case TrackWeatherCondition.ActiveRainstorm:
                    roughness = 0.12f;
                    metallic = 0.20f;
                    wetTint = new Color(0.80f, 0.82f, 0.88f);
                    if (rainParticles != null) rainParticles.Play();
                    break;

                case TrackWeatherCondition.HotNoonHaze:
                    roughness = 0.55f;
                    metallic = 0.0f;
                    wetTint = new Color(1.02f, 0.98f, 0.95f);
                    if (rainParticles != null) rainParticles.Stop();
                    break;
            }

            if (trackRenderer != null)
            {
                trackRenderer.GetPropertyBlock(_propBlock);
                _propBlock.SetFloat("_Roughness", roughness);
                _propBlock.SetFloat("_Metallic", metallic);
                _propBlock.SetFloat("_Smoothness", 1.0f - roughness);
                _propBlock.SetColor("_Color", wetTint);
                trackRenderer.SetPropertyBlock(_propBlock);
            }
        }

        /// <summary>
        /// Trigger water spray from sprint spike shoes on wet track foot-strikes.
        /// </summary>
        public void TriggerSpikeFootstrikeSpray(Vector3 footPosition)
        {
            if (currentWeather == TrackWeatherCondition.WetPostRain || currentWeather == TrackWeatherCondition.ActiveRainstorm)
            {
                if (spikeWaterSprayParticles != null)
                {
                    spikeWaterSprayParticles.transform.position = footPosition;
                    spikeWaterSprayParticles.Emit(12);
                }
            }
        }
    }
}
