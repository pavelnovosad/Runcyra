using System;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace RunCyra.Stadium
{
    public enum StadiumLightingAtmosphere
    {
        OlympicNoon,       // Bright midday championship (60° sun, crisp shadows)
        GoldenHourFinals,  // Dramatic twilight sunset (14° sun, warm gold rim light)
        NightGrandPrix,    // 4-tower metal halide floodlights, dark sky, intense spots
        OvercastMorning    // Soft diffuse light, high track saturation
    }

    /// <summary>
    /// Controls stadium environmental conditions, dynamic sun angles, floodlights,
    /// shadow parameters, and atmosphere presets.
    /// </summary>
    public class StadiumAtmosphereDirector : MonoBehaviour
    {
        [Header("Lighting References")]
        public Light directionalSun;
        public Light[] floodlightTowers;
        public Volume postProcessVolume;

        [Header("Current Atmosphere Preset")]
        public StadiumLightingAtmosphere currentAtmosphere = StadiumLightingAtmosphere.OlympicNoon;

        private void Start()
        {
            ApplyAtmosphere(currentAtmosphere);
        }

        public void ApplyAtmosphere(StadiumLightingAtmosphere atmosphere)
        {
            currentAtmosphere = atmosphere;

            switch (atmosphere)
            {
                case StadiumLightingAtmosphere.OlympicNoon:
                    if (directionalSun != null)
                    {
                        directionalSun.transform.rotation = Quaternion.Euler(58f, -25f, 0f);
                        directionalSun.color = new Color(1.0f, 0.97f, 0.92f);
                        directionalSun.intensity = 1.85f;
                        directionalSun.shadowStrength = 0.90f;
                    }
                    SetFloodlights(0.4f);
                    break;

                case StadiumLightingAtmosphere.GoldenHourFinals:
                    if (directionalSun != null)
                    {
                        directionalSun.transform.rotation = Quaternion.Euler(14f, -48f, 0f);
                        directionalSun.color = new Color(1.0f, 0.72f, 0.38f);
                        directionalSun.intensity = 2.4f;
                        directionalSun.shadowStrength = 0.95f;
                    }
                    SetFloodlights(1.8f);
                    break;

                case StadiumLightingAtmosphere.NightGrandPrix:
                    if (directionalSun != null)
                    {
                        directionalSun.transform.rotation = Quaternion.Euler(80f, 0f, 0f);
                        directionalSun.color = new Color(0.12f, 0.18f, 0.32f);
                        directionalSun.intensity = 0.15f;
                        directionalSun.shadowStrength = 0.40f;
                    }
                    SetFloodlights(3.2f);
                    break;

                case StadiumLightingAtmosphere.OvercastMorning:
                    if (directionalSun != null)
                    {
                        directionalSun.transform.rotation = Quaternion.Euler(70f, -10f, 0f);
                        directionalSun.color = new Color(0.90f, 0.92f, 0.96f);
                        directionalSun.intensity = 1.35f;
                        directionalSun.shadowStrength = 0.65f;
                    }
                    SetFloodlights(0.8f);
                    break;
            }
        }

        private void SetFloodlights(float intensity)
        {
            if (floodlightTowers == null) return;
            foreach (var f in floodlightTowers)
            {
                if (f != null)
                {
                    f.enabled = intensity > 0.05f;
                    f.intensity = intensity;
                }
            }
        }
    }
}
