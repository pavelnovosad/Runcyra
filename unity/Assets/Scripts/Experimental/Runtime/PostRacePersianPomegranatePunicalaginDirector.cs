using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Persian Pomegranate Punicalagin & Punicic Acid Dermal Director.
    /// Simulates ancient Persian botanical endothelial protection using organic Pomegranate punicalagin polyphenols and Omega-5 punicic acid:
    /// Boosts microvascular nitric oxide synthesis (+85%), extinguishes solar UV lipid hydroperoxides (-65%), and imparts a glowing ruby-crimson satin luster.
    /// </summary>
    public class PostRacePersianPomegranatePunicalaginDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct PersianPomegranateState
        {
            public float microvascularEndothelialBoostPct;// +85.0%
            public float lipidHydroperoxideDefensePct;    // +65.0%
            public float rubyCrimsonSatinLuster01;        // 0.98
            public bool isPomegranateTreatmentActive;
            public string pomegranateClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Persian pomegranate dermal therapy.
        /// </summary>
        public static PersianPomegranateState EvaluatePomegranateTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float endo = 50.0f + ((mins / 30.0f) * 35.0f);   // Up to +85%
            float hydro = 35.0f + ((mins / 30.0f) * 30.0f);  // Up to +65%
            float luster = 0.75f + ((mins / 30.0f) * 0.23f); // Up to 0.98

            string summary = $"PERSIAN POMEGRANATE WRAP: {mins} Mins | Endothelial NO: +{endo:F0}% | Hydroperoxide Defense: +{hydro:F0}% | Ruby Sheen: {luster * 100:F0}%";

            return new PersianPomegranateState
            {
                microvascularEndothelialBoostPct = endo,
                lipidHydroperoxideDefensePct = hydro,
                rubyCrimsonSatinLuster01 = luster,
                isPomegranateTreatmentActive = true,
                pomegranateClinicalSummary = summary
            };
        }
    }
}
