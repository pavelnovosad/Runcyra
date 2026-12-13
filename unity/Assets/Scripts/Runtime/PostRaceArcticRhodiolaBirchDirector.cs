using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Arctic Rhodiola Rosea & Nordic Birch Sap Dermal Director.
    /// Simulates extreme sub-zero botanical adaptogenic recovery using wild Arctic Rhodiola rosea (salidroside) and organic Nordic silver birch sap:
    /// Fortifies cellular adaptogenic resistance against thermal racing stress (+80%), mitigates cortisol breakdown (-60%), and delivers a frosty Nordic glacial luster.
    /// </summary>
    public class PostRaceArcticRhodiolaBirchDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ArcticRhodiolaState
        {
            public float adaptogenicStressResiliencePct;// +80.0%
            public float cortisolDamageDefensePct;      // +60.0%
            public float nordicGlacialLuster01;         // 0.97
            public bool isRhodiolaTreatmentActive;
            public string rhodiolaClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Arctic Rhodiola and birch sap therapy.
        /// </summary>
        public static ArcticRhodiolaState EvaluateRhodiolaTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float adapt = 45.0f + ((mins / 30.0f) * 35.0f);  // Up to +80%
            float cort = 30.0f + ((mins / 30.0f) * 30.0f);   // Up to +60%
            float luster = 0.70f + ((mins / 30.0f) * 0.27f); // Up to 0.97

            string summary = $"ARCTIC RHODIOLA & BIRCH WRAP: {mins} Mins | Adaptogenic Shield: +{adapt:F0}% | Cortisol Defense: +{cort:F0}% | Glacial Sheen: {luster * 100:F0}%";

            return new ArcticRhodiolaState
            {
                adaptogenicStressResiliencePct = adapt,
                cortisolDamageDefensePct = cort,
                nordicGlacialLuster01 = luster,
                isRhodiolaTreatmentActive = true,
                rhodiolaClinicalSummary = summary
            };
        }
    }
}
