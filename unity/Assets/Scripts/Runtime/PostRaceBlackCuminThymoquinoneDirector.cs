using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Ethiopian Black Seed & Liposomal Thymoquinone Dermal Director.
    /// Simulates ancient botanical dermaceutical immunoprotection using Ethiopian black cumin seed oil (Nigella sativa) and bio-available liposomal thymoquinone:
    /// Recharges cutaneous immune defense (+80%), protects against locker-room/track pathogens (-60%), and leaves an obsidian herbal satiny sheen.
    /// </summary>
    public class PostRaceBlackCuminThymoquinoneDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct BlackCuminThymoquinoneState
        {
            public float cutaneousImmunityBoostPct;    // +80.0%
            public float pathogenMicrobialDefensePct;  // +60.0%
            public float obsidianHerbalSatinGlow01;    // 0.97
            public bool isBlackCuminTreatmentActive;
            public string blackCuminClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of black cumin seed oil and thymoquinone therapy.
        /// </summary>
        public static BlackCuminThymoquinoneState EvaluateBlackCuminTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float immune = 45.0f + ((mins / 30.0f) * 35.0f);  // Up to +80%
            float path = 30.0f + ((mins / 30.0f) * 30.0f);    // Up to +60%
            float glow = 0.70f + ((mins / 30.0f) * 0.27f);    // Up to 0.97

            string summary = $"ETHIOPIAN BLACK SEED WRAP: {mins} Mins | Cutaneous Immunity: +{immune:F0}% | Pathogen Shield: +{path:F0}% | Obsidian Sheen: {glow * 100:F0}%";

            return new BlackCuminThymoquinoneState
            {
                cutaneousImmunityBoostPct = immune,
                pathogenMicrobialDefensePct = path,
                obsidianHerbalSatinGlow01 = glow,
                isBlackCuminTreatmentActive = true,
                blackCuminClinicalSummary = summary
            };
        }
    }
}
