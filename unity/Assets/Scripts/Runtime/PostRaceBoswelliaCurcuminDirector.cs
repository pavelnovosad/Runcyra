using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Boswellia Serrata AKBA & Liposomal Curcumin Dermal Director.
    /// Simulates Ayurvedic anti-inflammatory synergy combining acetyl-11-keto-beta-boswellic acid (AKBA) and bio-available liposomal Curcumin:
    /// Selectively inhibits the 5-LOX and NF-kB inflammatory cascades (+85%), relieves tendon/joint micro-trauma (-65%), and imparts a sacred golden frankincense resinous luster.
    /// </summary>
    public class PostRaceBoswelliaCurcuminDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct BoswelliaCurcuminState
        {
            public float fiveLoxInhibitionBoostPct;   // +85.0%
            public float tendonTraumaReliefPct;       // +65.0%
            public float goldenFrankincenseLuster01;  // 0.98
            public bool isBoswelliaTreatmentActive;
            public string boswelliaClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Boswellia and Curcumin dermal therapy.
        /// </summary>
        public static BoswelliaCurcuminState EvaluateBoswelliaTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float lox = 50.0f + ((mins / 30.0f) * 35.0f);    // Up to +85%
            float trauma = 35.0f + ((mins / 30.0f) * 30.0f); // Up to +65%
            float luster = 0.75f + ((mins / 30.0f) * 0.23f); // Up to 0.98

            string summary = $"BOSWELLIA & CURCUMIN WRAP: {mins} Mins | 5-LOX Blockade: +{lox:F0}% | Tendon Relief: +{trauma:F0}% | Golden Sheen: {luster * 100:F0}%";

            return new BoswelliaCurcuminState
            {
                fiveLoxInhibitionBoostPct = lox,
                tendonTraumaReliefPct = trauma,
                goldenFrankincenseLuster01 = luster,
                isBoswelliaTreatmentActive = true,
                boswelliaClinicalSummary = summary
            };
        }
    }
}
