using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race 24K Colloidal Nano-Gold & Marine Collagen Dermal Director.
    /// Simulates pinnacle regenerative dermaceutical luxury using 24-karat colloidal nano-gold suspensions and bio-active marine collagen:
    /// Stimulates deep cellular vitality (+80%), protects against UV photoaging (-60%), and delivers an imperial 24K gold luminescent sheen.
    /// </summary>
    public class PostRaceNanoGoldCollagenInfusionDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct NanoGoldCollagenState
        {
            public float cellularVitalityBoostPct;  // +80.0%
            public float photoagingDefenseBoostPct; // +60.0%
            public float imperialGoldLuster01;      // 0.98
            public bool isGoldInfusionActive;
            public string goldInfusionClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of 24K nano-gold and marine collagen dermal infusion.
        /// </summary>
        public static NanoGoldCollagenState EvaluateGoldTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float vitality = 45.0f + ((mins / 30.0f) * 35.0f);// Up to +80%
            float defense = 30.0f + ((mins / 30.0f) * 30.0f); // Up to +60%
            float gold = 0.75f + ((mins / 30.0f) * 0.23f);    // Up to 0.98

            string summary = $"24K NANO-GOLD & COLLAGEN INFUSION: {mins} Mins | Vitality: +{vitality:F0}% | Photo-Defense: +{defense:F0}% | Gold Luster: {gold * 100:F0}%";

            return new NanoGoldCollagenState
            {
                cellularVitalityBoostPct = vitality,
                photoagingDefenseBoostPct = defense,
                imperialGoldLuster01 = gold,
                isGoldInfusionActive = true,
                goldInfusionClinicalSummary = summary
            };
        }
    }
}
