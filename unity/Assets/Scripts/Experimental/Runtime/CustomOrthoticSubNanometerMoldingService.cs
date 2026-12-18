using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Sub-Nanometer Laser Foot Scan & Carbon Orthotic Molding Service.
    /// Manages the custom equipment laboratory's 3D laser foot scanning and carbon-fiber insole thermoforming:
    /// Sub-millimeter arch contour personalization, +15% plantar pressure distribution uniformity, and -35% metatarsal stress fracture reduction.
    /// </summary>
    public class CustomOrthoticSubNanometerMoldingService : MonoBehaviour
    {
        [System.Serializable]
        public struct CustomOrthoticState
        {
            public float plantarPressureUniformityBoostPct;// +15.0%
            public float metatarsalStressReductionPct;    // -35.0%
            public float insoleWeightGrams;               // 28.0g (ultra-light carbon)
            public bool isOrthoticMolded;
            public string customOrthoticReport;
        }

        /// <summary>
        /// Pure static calculation of custom carbon orthotic insole molding.
        /// </summary>
        public static CustomOrthoticState MoldCustomOrthotics(
            int orthoticQualityTier)
        {
            int tier = Mathf.Clamp(orthoticQualityTier, 1, 5);
            float uniformity = 8.0f + ((tier / 5.0f) * 7.0f); // Up to +15%
            float stress = 15.0f + ((tier / 5.0f) * 20.0f);   // Up to -35%

            string report = $"CUSTOM CARBON ORTHOTIC (Tier {tier} 3D Laser Mold): Pressure Balance: +{uniformity:F0}% | Stress Shield: -{stress:F0}% | Weight: 28g [CUSTOM ARCH PROFILE]";

            return new CustomOrthoticState
            {
                plantarPressureUniformityBoostPct = uniformity,
                metatarsalStressReductionPct = stress,
                insoleWeightGrams = 28.0f,
                isOrthoticMolded = true,
                customOrthoticReport = report
            };
        }
    }
}
