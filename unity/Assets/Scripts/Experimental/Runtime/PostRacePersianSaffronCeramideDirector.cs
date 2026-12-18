using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Persian Saffron Crocin & Phytoceramides Dermal Director.
    /// Simulates royal botanical dermal photoprotection and mitochondrial energizing using pure Persian Saffron (crocin & safranal) and biomimetic phytoceramides:
    /// Recharges cellular neuro-photonic mitochondrial ATP (+85%), defends against ultraviolet and track heat damage (-65%), and imparts a glowing saffron amber-gold luster.
    /// </summary>
    public class PostRacePersianSaffronCeramideDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct PersianSaffronState
        {
            public float mitochondrialPhotonicBoostPct;// +85.0%
            public float photoOxidativeDefensePct;     // +65.0%
            public float saffronAmberGoldLuster01;     // 0.98
            public bool isSaffronTreatmentActive;
            public string saffronClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Persian saffron and phytoceramides therapy.
        /// </summary>
        public static PersianSaffronState EvaluateSaffronTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float photo = 50.0f + ((mins / 30.0f) * 35.0f);  // Up to +85%
            float def = 35.0f + ((mins / 30.0f) * 30.0f);    // Up to +65%
            float luster = 0.75f + ((mins / 30.0f) * 0.23f); // Up to 0.98

            string summary = $"PERSIAN SAFFRON & CERAMIDES WRAP: {mins} Mins | Photonic ATP: +{photo:F0}% | Photo-Defense: +{def:F0}% | Amber-Gold Sheen: {luster * 100:F0}%";

            return new PersianSaffronState
            {
                mitochondrialPhotonicBoostPct = photo,
                photoOxidativeDefensePct = def,
                saffronAmberGoldLuster01 = luster,
                isSaffronTreatmentActive = true,
                saffronClinicalSummary = summary
            };
        }
    }
}
