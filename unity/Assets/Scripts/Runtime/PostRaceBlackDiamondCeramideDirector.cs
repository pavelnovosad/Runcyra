using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Micronized Black Diamond Dust & Ceramide Complex Director.
    /// Simulates pinnacle dermaceutical surface restoration using micronized black diamond crystals and multi-ceramide barrier lipids (Ceramides 1/3/6-II):
    /// Rebuilds stratum corneum integrity (+80%), reduces transepidermal water loss (-60% TEWL), and produces a black diamond prismatic luster.
    /// </summary>
    public class PostRaceBlackDiamondCeramideDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct BlackDiamondCeramideState
        {
            public float stratumCorneumRepairBoostPct;// +80.0%
            public float tewlWaterLossReductionPct;   // -60.0%
            public float blackDiamondPrismaticGlow01; // 0.98
            public bool isDiamondTreatmentActive;
            public string diamondClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of black diamond and ceramide dermal infusion.
        /// </summary>
        public static BlackDiamondCeramideState EvaluateDiamondTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float repair = 45.0f + ((mins / 30.0f) * 35.0f);  // Up to +80%
            float tewl = 30.0f + ((mins / 30.0f) * 30.0f);    // Up to -60%
            float glow = 0.75f + ((mins / 30.0f) * 0.23f);    // Up to 0.98

            string summary = $"BLACK DIAMOND & CERAMIDE MATRIX: {mins} Mins | Barrier Repair: +{repair:F0}% | TEWL Defense: -{tewl:F0}% | Diamond Sheen: {glow * 100:F0}%";

            return new BlackDiamondCeramideState
            {
                stratumCorneumRepairBoostPct = repair,
                tewlWaterLossReductionPct = tewl,
                blackDiamondPrismaticGlow01 = glow,
                isDiamondTreatmentActive = true,
                diamondClinicalSummary = summary
            };
        }
    }
}
