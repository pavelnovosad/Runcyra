using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race White Alba Truffle Enzyme & Pearl Conchiolin Dermal Director.
    /// Simulates ultra-prestigious dermal revitalization using Italian Alba white truffle superoxide dismutase (SOD) and Akoya pearl conchiolin:
    /// Upregulates endogenous antioxidant defenses (+75%), clears photo-induced pigmentation (-55%), and creates an iridescent mother-of-pearl luster.
    /// </summary>
    public class PostRaceWhiteTrufflePearlLuminescenceDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct WhiteTrufflePearlState
        {
            public float antioxidantEnzymeBoostPct; // +75.0%
            public float pigmentationReductionPct;  // -55.0%
            public float motherOfPearlIridescence01; // 0.97
            public bool isTrufflePearlTreatmentActive;
            public string trufflePearlClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of white truffle and pearl conchiolin therapy.
        /// </summary>
        public static WhiteTrufflePearlState EvaluateTruffleTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float enzyme = 40.0f + ((mins / 30.0f) * 35.0f);   // Up to +75%
            float pigment = 25.0f + ((mins / 30.0f) * 30.0f);  // Up to -55%
            float pearl = 0.70f + ((mins / 30.0f) * 0.27f);    // Up to 0.97

            string summary = $"ALBA WHITE TRUFFLE & PEARL CONCHIOLIN: {mins} Mins | Antioxidant SOD: +{enzyme:F0}% | Pigmentation Defense: -{pigment:F0}% | Pearl Glow: {pearl * 100:F0}%";

            return new WhiteTrufflePearlState
            {
                antioxidantEnzymeBoostPct = enzyme,
                pigmentationReductionPct = pigment,
                motherOfPearlIridescence01 = pearl,
                isTrufflePearlTreatmentActive = true,
                trufflePearlClinicalSummary = summary
            };
        }
    }
}
