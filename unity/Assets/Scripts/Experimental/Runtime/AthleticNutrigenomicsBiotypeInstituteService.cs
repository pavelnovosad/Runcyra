using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Nutrigenomics & Mitochondrial Biogenesis Research Institute Service.
    /// Manages the athlete's specialized DNA-guided metabolic nutrition center:
    /// Genomic profiling (ACTN3, ACE, PGC-1a), customized micro-nutrient timing, +25% mitochondrial biogenesis, and -35% GI inflammation.
    /// </summary>
    public class AthleticNutrigenomicsBiotypeInstituteService : MonoBehaviour
    {
        [System.Serializable]
        public struct NutrigenomicsState
        {
            public string geneticProfileId;      // e.g. "ACTN3-RR • Alpha Sprinter"
            public float mitochondrialBiogenesisBoostPct;// +25.0%
            public float gastrointestinalInflammationReductionPct;// -35.0%
            public bool isDnaNutritionalPlanActive;
            public string genomicMetabolismLog;
        }

        /// <summary>
        /// Pure static calculation of nutrigenomics optimization and cellular energy gains.
        /// </summary>
        public static NutrigenomicsState EvaluateNutrigenomicsPlan(
            int researchTier,
            bool isActn3FastTwitchDominant = true)
        {
            int tier = Mathf.Clamp(researchTier, 1, 5);
            float biogenesis = 10.0f + (tier * 3.0f); // Up to +25%
            float inflammation = 15.0f + (tier * 4.0f); // Up to -35%

            string profile = isActn3FastTwitchDominant ? "ACTN3-RR (Fast-Twitch Alpha Sprinter)" : "ACE-II (Aerobic Endurance Optimizer)";
            string log = $"NUTRIGENOMICS LAB [Tier {tier}]: {profile} | Mitochondrial Density: +{biogenesis:F0}% | Gut Inflammation: -{inflammation:F0}%";

            return new NutrigenomicsState
            {
                geneticProfileId = profile,
                mitochondrialBiogenesisBoostPct = biogenesis,
                gastrointestinalInflammationReductionPct = inflammation,
                isDnaNutritionalPlanActive = true,
                genomicMetabolismLog = log
            };
        }
    }
}
