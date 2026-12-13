using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Hydrolyzed Silk Fibroin & Elastin Dermal Peptide Director.
    /// Simulates luxury sprint post-race skin restoration: Hydrolyzed silk protein fibroin & bio-active
    /// elastin peptide wraps across shoulders and hamstrings, +60% skin elasticity rebound, and luminescent satin sheen.
    /// </summary>
    public class PostRaceSilkPeptideElastinDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SilkPeptideDermalState
        {
            public float skinElasticityReboundPct;// +60.0%
            public float moistureRetentionBoostPct;// +65.0%
            public float satinSheenLuminescence01;// 0.90
            public bool isSilkPeptideInfused;
            public string peptideClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of silk peptide and elastin infusion.
        /// </summary>
        public static SilkPeptideDermalState EvaluateSilkPeptideWrap(
            int wrapDurationMinutes)
        {
            int mins = Mathf.Clamp(wrapDurationMinutes, 10, 30);
            float elasticity = 30.0f + ((mins / 30.0f) * 30.0f); // Up to +60%
            float moisture = 35.0f + ((mins / 30.0f) * 30.0f);   // Up to +65%
            float sheen = 0.50f + ((mins / 30.0f) * 0.40f);      // Up to 0.90

            string summary = $"SILK FIBROIN & ELASTIN WRAP: {mins} Mins | Elasticity: +{elasticity:F0}% | Moisture: +{moisture:F0}% | Satin Sheen: {sheen * 100:F0}%";

            return new SilkPeptideDermalState
            {
                skinElasticityReboundPct = elasticity,
                moistureRetentionBoostPct = moisture,
                satinSheenLuminescence01 = sheen,
                isSilkPeptideInfused = true,
                peptideClinicalSummary = summary
            };
        }
    }
}
