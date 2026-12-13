using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Infield Lawn Mower Striping & Dynamic Grass LOD Shader Director.
    /// Simulates dual-tone alternating mower roller stripes (Olympic dark/light grass patterns),
    /// wind vector blade sway bending, and javelin ground impalement turf divots.
    /// </summary>
    public class DynamicGrassLODShaderDirector : MonoBehaviour
    {
        public enum GrassMowerPattern
        {
            AlternatingStripes5m, // Standard Olympic horizontal bands
            CrossHatchCheckerboard,// Prestigious diamond lawn pattern
            RadialCircularBands,   // Concentric curve rings
            SmoothUniformGreen    // Clean natural meadow
        }

        [System.Serializable]
        public struct GrassShadingParameters
        {
            public GrassMowerPattern pattern;
            public Color lightStripeColor;       // Light reflection side
            public Color darkStripeColor;        // Shadow reflection side
            public float stripeFrequencyMeters;  // Width of each strip (e.g. 5.0m)
            public float windSwaySpeedHz;        // Blade sway frequency
            public float windBendAngleDeg;       // Angle grass blades lean in wind
            public float specularHighlightPbr;   // Grass cuticle sheen
            public string patternDescription;
        }

        /// <summary>
        /// Pure static calculation of stadium turf shader parameters.
        /// </summary>
        public static GrassShadingParameters CalculateGrassShading(
            GrassMowerPattern pattern,
            float windSpeedMps,
            bool isWetFromRain)
        {
            Color lightGreen = new Color(0.24f, 0.65f, 0.22f, 1.0f);
            Color darkGreen  = new Color(0.14f, 0.48f, 0.16f, 1.0f);

            if (isWetFromRain)
            {
                lightGreen = new Color(0.18f, 0.52f, 0.20f, 1.0f);
                darkGreen  = new Color(0.10f, 0.38f, 0.12f, 1.0f);
            }

            float swayHz = Mathf.Clamp(0.8f + (windSpeedMps * 0.25f), 0.5f, 3.5f);
            float bendAngle = Mathf.Clamp(windSpeedMps * 3.5f, 2.0f, 28.0f);
            float specular = isWetFromRain ? 0.75f : 0.28f;

            string desc = pattern switch
            {
                GrassMowerPattern.CrossHatchCheckerboard => "Diamond Cross-Hatch Lawn (Championship Arena)",
                GrassMowerPattern.RadialCircularBands => "Concentric Field Rings Pattern",
                GrassMowerPattern.SmoothUniformGreen => "Uniform Natural Turf",
                _ => "Olympic 5m Alternating Mower Stripes"
            };

            return new GrassShadingParameters
            {
                pattern = pattern,
                lightStripeColor = lightGreen,
                darkStripeColor = darkGreen,
                stripeFrequencyMeters = 5.0f,
                windSwaySpeedHz = swayHz,
                windBendAngleDeg = bendAngle,
                specularHighlightPbr = specular,
                patternDescription = desc
            };
        }
    }
}
