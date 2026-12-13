using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Fermented Kombucha Probiotics & Hyaluronic Acid Dermal Director.
    /// Simulates post-race skin revitalization using bio-fermented black tea kombucha probiotics and multi-molecular weight hyaluronic acid:
    /// Deep cellular moisture lock (+75%), reverses cutaneous glycation damage (-50%), and delivers a mirror-like translucent glass skin luster.
    /// </summary>
    public class PostRaceKombuchaFermentHyaluronicDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct KombuchaHyaluronicState
        {
            public float cellularMoistureLockBoostPct;// +75.0%
            public float glycationStressReductionPct; // -50.0%
            public float translucentGlassSkinLuster01; // 0.96
            public bool isKombuchaTreatmentActive;
            public string kombuchaClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of kombucha ferment and hyaluronic acid therapy.
        /// </summary>
        public static KombuchaHyaluronicState EvaluateKombuchaTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float moisture = 40.0f + ((mins / 30.0f) * 35.0f); // Up to +75%
            float glycation = 25.0f + ((mins / 30.0f) * 25.0f);// Up to -50%
            float glass = 0.70f + ((mins / 30.0f) * 0.26f);    // Up to 0.96

            string summary = $"KOMBUCHA & HYALURONIC INFUSION: {mins} Mins | Moisture Lock: +{moisture:F0}% | Anti-Glycation: -{glycation:F0}% | Glass Luster: {glass * 100:F0}%";

            return new KombuchaHyaluronicState
            {
                cellularMoistureLockBoostPct = moisture,
                glycationStressReductionPct = glycation,
                translucentGlassSkinLuster01 = glass,
                isKombuchaTreatmentActive = true,
                kombuchaClinicalSummary = summary
            };
        }
    }
}
