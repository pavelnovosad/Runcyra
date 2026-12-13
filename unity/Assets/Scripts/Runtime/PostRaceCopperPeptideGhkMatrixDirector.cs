using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Copper Tripeptide-1 (GHK-Cu) & Blue Silicon Dermal Director.
    /// Simulates advanced dermaceutical remodeling using copper tripeptide (GHK-Cu) and bio-active marine silicon:
    /// Stimulates type I/III collagen synthesis (+75%), reverses cellular micro-scarring (-60%), and leaves a sapphire satin metallic luster.
    /// </summary>
    public class PostRaceCopperPeptideGhkMatrixDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct CopperPeptideState
        {
            public float collagenSynthesisBoostPct; // +75.0%
            public float microScarringReductionPct; // -60.0%
            public float sapphireMetallicLuster01;  // 0.97
            public bool isCopperPeptideActive;
            public string copperPeptideClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of copper peptide and silicon dermal therapy.
        /// </summary>
        public static CopperPeptideState EvaluateCopperTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float collagen = 40.0f + ((mins / 30.0f) * 35.0f); // Up to +75%
            float scarring = 30.0f + ((mins / 30.0f) * 30.0f); // Up to -60%
            float sapphire = 0.70f + ((mins / 30.0f) * 0.27f); // Up to 0.97

            string summary = $"GHK-Cu COPPER PEPTIDE MATRIX: {mins} Mins | Collagen Synthesis: +{collagen:F0}% | Micro-Repair: -{scarring:F0}% | Sapphire Luster: {sapphire * 100:F0}%";

            return new CopperPeptideState
            {
                collagenSynthesisBoostPct = collagen,
                microScarringReductionPct = scarring,
                sapphireMetallicLuster01 = sapphire,
                isCopperPeptideActive = true,
                copperPeptideClinicalSummary = summary
            };
        }
    }
}
