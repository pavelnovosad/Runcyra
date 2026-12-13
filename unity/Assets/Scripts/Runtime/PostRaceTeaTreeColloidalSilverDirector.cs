using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Australian Tea Tree & Colloidal Silver Dermal Shield Director.
    /// Simulates antiseptic and cooling post-hurdle toe-box recovery:
    /// Australian Melaleuca tea tree essential oil & 20ppm colloidal silver nano-particles (+70% antimicrobial hygiene), blister prevention, and refreshing mint cooling.
    /// </summary>
    public class PostRaceTeaTreeColloidalSilverDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct TeaTreeSilverDermalState
        {
            public float antimicrobialHygieneBoostPct;// +70.0%
            public float blisterMitigationRatePct;    // +65.0%
            public float herbalCoolingFreshness01;    // 0.90
            public bool isAntisepticShieldActive;
            public string footbedClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of tea tree and colloidal silver footbed therapy.
        /// </summary>
        public static TeaTreeSilverDermalState EvaluateFootbedTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 5, 20);
            float hygiene = 40.0f + ((mins / 20.0f) * 30.0f); // Up to +70%
            float blister = 35.0f + ((mins / 20.0f) * 30.0f); // Up to +65%
            float fresh = 0.60f + ((mins / 20.0f) * 0.30f);   // Up to 0.90

            string summary = $"TEA TREE & NANO-SILVER SHIELD: {mins} Mins | Hygiene: +{hygiene:F0}% | Blister Defense: +{blister:F0}% | Freshness: {fresh * 100:F0}%";

            return new TeaTreeSilverDermalState
            {
                antimicrobialHygieneBoostPct = hygiene,
                blisterMitigationRatePct = blister,
                herbalCoolingFreshness01 = fresh,
                isAntisepticShieldActive = true,
                footbedClinicalSummary = summary
            };
        }
    }
}
