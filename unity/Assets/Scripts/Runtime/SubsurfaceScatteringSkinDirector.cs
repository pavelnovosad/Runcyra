using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Subsurface Scattering (SSS) Skin, Sweat Sheen & Vascularity Director.
    /// Controls skin light diffusion against backlights, metabolic sweat accumulation (roughness reduction),
    /// micro-specular glistening highlights, and subdermal hemoglobin strain flushing.
    /// </summary>
    public class SubsurfaceScatteringSkinDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SkinShadingState
        {
            public float sssDiffusionRadius;     // Depth of light penetration (0.015m to 0.035m)
            public Color sssSubsurfaceColor;     // Deep blood red/amber
            public float sweatGlossiness01;      // 0.0 (dry velvet) to 1.0 (drenched sprint finish)
            public float microSpecularRoughness; // 0.68 down to 0.12
            public float vascularStrainStrength;// Vein displacement and flush
            public Color epidermalTint;          // Dynamic flush color
            public string skinVisualSummary;
        }

        /// <summary>
        /// Pure static calculation of PBR skin shader parameters based on exertion, temperature and distance.
        /// </summary>
        public static SkinShadingState CalculateSkinProperties(
            float athleteHeartRateBpm,
            float raceProgress01,
            float ambientTempCelsius,
            float athleteBaseStamina)
        {
            // Sweat accumulation scales with heart rate and race distance
            float exertion = Mathf.Clamp01((athleteHeartRateBpm - 120f) / 70f);
            float heatFactor = Mathf.Clamp01((ambientTempCelsius - 18f) / 16f);
            float sweatAmount = Mathf.Clamp01((raceProgress01 * 0.55f) + (exertion * 0.35f) + (heatFactor * 0.20f));

            // Roughness drops from 0.68 (dry skin) to 0.14 (sweat drenched)
            float roughness = Mathf.Lerp(0.68f, 0.14f, sweatAmount);

            // SSS diffusion: more pronounced in hot conditions (vasodilation)
            float sssRadius = 0.022f + (exertion * 0.008f);

            // Subdermal flush: high exertion causes facial flushing and vascular strain
            float vascularity = Mathf.Clamp01((exertion * 0.75f) + (raceProgress01 * 0.35f));

            Color flushTint = Color.Lerp(
                new Color(1.0f, 1.0f, 1.0f, 1.0f),
                new Color(1.05f, 0.92f, 0.90f, 1.0f), // Warm flushed undertone
                vascularity
            );

            return new SkinShadingState
            {
                sssDiffusionRadius = sssRadius,
                sssSubsurfaceColor = new Color(0.85f, 0.22f, 0.12f, 1.0f), // Blood red SSS
                sweatGlossiness01 = sweatAmount,
                microSpecularRoughness = roughness,
                vascularStrainStrength = vascularity,
                epidermalTint = flushTint,
                skinVisualSummary = $"Skin SSS: Sweat={sweatAmount * 100:F0}% | Roughness={roughness:F2} | Vascularity={vascularity:F2}"
            };
        }
    }
}
