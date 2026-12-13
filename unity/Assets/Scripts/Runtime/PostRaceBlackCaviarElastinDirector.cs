using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Black Beluga Caviar Phospholipids & Marine Elastin Director.
    /// Simulates ultra-luxurious post-race skin restoration using Beluga caviar phospholipid liposomes and hydrolysed marine elastin:
    /// Restores dermal matrix cellular density (+75%), prevents photo-damage micro-wrinkling (-55%), and provides a deep obsidian satin luster.
    /// </summary>
    public class PostRaceBlackCaviarElastinDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct BlackCaviarState
        {
            public float cellularDensityBoostPct;   // +75.0%
            public float dehydrationWrinkleReliefPct;// -55.0%
            public float obsidianSatinFinish01;     // 0.97
            public bool isCaviarTreatmentActive;
            public string caviarClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of black caviar and marine elastin dermal therapy.
        /// </summary>
        public static BlackCaviarState EvaluateCaviarTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float density = 40.0f + ((mins / 30.0f) * 35.0f); // Up to +75%
            float wrinkles = 25.0f + ((mins / 30.0f) * 30.0f);// Up to -55%
            float obsidian = 0.70f + ((mins / 30.0f) * 0.27f);// Up to 0.97

            string summary = $"BELUGA CAVIAR & ELASTIN WRAP: {mins} Mins | Matrix Density: +{density:F0}% | Wrinkle Relief: -{wrinkles:F0}% | Obsidian Velvet: {obsidian * 100:F0}%";

            return new BlackCaviarState
            {
                cellularDensityBoostPct = density,
                dehydrationWrinkleReliefPct = wrinkles,
                obsidianSatinFinish01 = obsidian,
                isCaviarTreatmentActive = true,
                caviarClinicalSummary = summary
            };
        }
    }
}
