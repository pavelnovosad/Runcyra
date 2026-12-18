using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Tahitian Monoi Oil & Gardenia Tiare Dermal Director.
    /// Simulates Polynesian botanical lipid restoration using authentic Appellation of Origin Tahitian Monoi oil and macerated Gardenia taitensis:
    /// Shields the stratum corneum lipid envelope (+80%), protects against wind stripping (-55%), and provides a delicate velvet floral satin sheen.
    /// </summary>
    public class PostRaceTahitianMonoiTiareDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct TahitianMonoiState
        {
            public float lipidEnvelopeShieldBoostPct;// +80.0%
            public float windburnStrippingDefensePct; // +55.0%
            public float velvetFloralSatinGlow01;    // 0.97
            public bool isMonoiTreatmentActive;
            public string monoiClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Tahitian Monoi oil dermal treatment.
        /// </summary>
        public static TahitianMonoiState EvaluateMonoiTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float lipid = 45.0f + ((mins / 30.0f) * 35.0f);  // Up to +80%
            float wind = 25.0f + ((mins / 30.0f) * 30.0f);   // Up to +55%
            float floral = 0.70f + ((mins / 30.0f) * 0.27f); // Up to 0.97

            string summary = $"TAHITIAN MONOI & TIARE WRAP: {mins} Mins | Lipid Shield: +{lipid:F0}% | Wind Defense: +{wind:F0}% | Floral Sheen: {floral * 100:F0}%";

            return new TahitianMonoiState
            {
                lipidEnvelopeShieldBoostPct = lipid,
                windburnStrippingDefensePct = wind,
                velvetFloralSatinGlow01 = floral,
                isMonoiTreatmentActive = true,
                monoiClinicalSummary = summary
            };
        }
    }
}
