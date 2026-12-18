using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Diamond Crystal Micro-Dermabrasion & 24K Colloidal Gold Serum Director.
    /// Simulates red-carpet celebrity Olympic aesthetic recovery: Diamond crystal micro-dermabrasion exfoliation,
    /// 24K colloidal nano-gold serum dermal infusion (+70% cellular hydration), and camera-ready runway luster.
    /// </summary>
    public class PostRaceDiamondMicroDermabrasionDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct DiamondGoldDermalState
        {
            public float particulateGrimeRemovedPct;// 100.0%
            public float cellularHydrationBoostPct;// +70.0%
            public float colloidalGoldLuster01;    // 0.95
            public bool isGoldSerumInfused;
            public string aestheticDermalSummary;
        }

        /// <summary>
        /// Pure static calculation of diamond micro-dermabrasion and colloidal gold serum infusion.
        /// </summary>
        public static DiamondGoldDermalState EvaluateDiamondGoldFacial(
            int treatmentDurationMinutes)
        {
            int mins = Mathf.Clamp(treatmentDurationMinutes, 10, 30);
            float hydration = 40.0f + ((mins / 30.0f) * 30.0f); // Up to +70%
            float luster = 0.60f + ((mins / 30.0f) * 0.35f);    // Up to 0.95

            string summary = $"DIAMOND & 24K GOLD FACIAL: {mins} Mins Treatment | Grime: 100% Removed | Hydration: +{hydration:F0}% | Gold Luster: {luster * 100:F0}% [RED-CARPET READY]";

            return new DiamondGoldDermalState
            {
                particulateGrimeRemovedPct = 100.0f,
                cellularHydrationBoostPct = hydration,
                colloidalGoldLuster01 = luster,
                isGoldSerumInfused = true,
                aestheticDermalSummary = summary
            };
        }
    }
}
