using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Physically-Based Sky & Atmosphere Kelvin Lighting System.
    /// Computes accurate Planck Blackbody radiation color curves (Kelvin to RGB),
    /// solar irradiance in Lux (up to 100,000 Lux), and atmospheric turbidity scattering.
    /// </summary>
    public class PhysicallyBasedSkyAtmosphereSystem : MonoBehaviour
    {
        [System.Serializable]
        public struct PhysicalLightState
        {
            public float colorTemperatureKelvin; // e.g. 5600K noon, 3200K golden hour
            public Color sunlightColorRgb;       // Linear RGB from Planck curve
            public float directIlluminanceLux;   // 2,500 to 100,000 Lux
            public float skyAmbientRatio;        // Direct vs indirect diffuse ratio
            public float atmosphericTurbidity;   // 2.0 (pure crystal) to 6.0 (humid haze)
            public string physicalPresetName;
        }

        /// <summary>
        /// Converts color temperature in Kelvin (1000K to 12000K) to accurate physical RGB.
        /// Based on Tanner Helland's Planckian locus approximation algorithm.
        /// </summary>
        public static Color KelvinToRgb(float kelvin)
        {
            float temp = Mathf.Clamp(kelvin, 1000f, 12000f) / 100f;
            float r, g, b;

            // Red
            if (temp <= 66f)
            {
                r = 255f;
            }
            else
            {
                r = temp - 60f;
                r = 329.698727446f * Mathf.Pow(r, -0.1332047592f);
                r = Mathf.Clamp(r, 0f, 255f);
            }

            // Green
            if (temp <= 66f)
            {
                g = temp;
                g = 99.4708025861f * Mathf.Log(g) - 161.1195681661f;
                g = Mathf.Clamp(g, 0f, 255f);
            }
            else
            {
                g = temp - 60f;
                g = 288.1221695283f * Mathf.Pow(g, -0.0755148492f);
                g = Mathf.Clamp(g, 0f, 255f);
            }

            // Blue
            if (temp >= 66f)
            {
                b = 255f;
            }
            else if (temp <= 19f)
            {
                b = 0f;
            }
            else
            {
                b = temp - 10f;
                b = 138.5177312231f * Mathf.Log(b) - 305.0447927307f;
                b = Mathf.Clamp(b, 0f, 255f);
            }

            return new Color(r / 255f, g / 255f, b / 255f, 1.0f);
        }

        /// <summary>
        /// Pure static calculation of physically based solar lighting properties.
        /// </summary>
        public static PhysicalLightState CalculatePhysicalSunlight(
            string timeOfDayPreset,
            bool isOvercastOrRainy)
        {
            string t = (timeOfDayPreset ?? "noon").ToLowerInvariant();
            float kelvin;
            float lux;
            float turbidity;
            string name;

            if (isOvercastOrRainy)
            {
                kelvin = 6500f; // Diffuse cool sky
                lux = 14000f;
                turbidity = 5.5f;
                name = "Overcast Diffuse Atmosphere (6500K, 14,000 Lux)";
            }
            else if (t.Contains("sunset") || t.Contains("golden"))
            {
                kelvin = 3200f; // Warm golden glow
                lux = 38000f;
                turbidity = 3.8f;
                name = "Golden Hour Sun (3200K, 38,000 Lux)";
            }
            else if (t.Contains("night") || t.Contains("floodlit"))
            {
                kelvin = 4200f; // Neutral white metal halide stadium lamps
                lux = 2500f;
                turbidity = 2.4f;
                name = "Arena Metal-Halide Floodlights (4200K, 2,500 Lux)";
            }
            else if (t.Contains("dawn") || t.Contains("morning"))
            {
                kelvin = 2800f;
                lux = 18000f;
                turbidity = 4.2f;
                name = "Dawn Sunrise Glow (2800K, 18,000 Lux)";
            }
            else
            {
                kelvin = 5600f; // Standard daylight D56
                lux = 95000f;
                turbidity = 2.2f;
                name = "Direct Midday Sun (5600K, 95,000 Lux)";
            }

            Color color = KelvinToRgb(kelvin);
            if (kelvin >= 5000f)
            {
                // Photometric white balance: eyes and renderers treat midday
                // sunlight as near-white, but the raw Planck locus at 5600 K still
                // carries a warm cast (blue ≈ 0.88). Blend daylight presets a
                // quarter of the way to white; warm golden-hour tones stay pure.
                color = Color.Lerp(color, Color.white, 0.25f);
            }
            float ambientRatio = isOvercastOrRainy ? 0.65f : 0.22f;

            return new PhysicalLightState
            {
                colorTemperatureKelvin = kelvin,
                sunlightColorRgb = color,
                directIlluminanceLux = lux,
                skyAmbientRatio = ambientRatio,
                atmosphericTurbidity = turbidity,
                physicalPresetName = name
            };
        }
    }
}
