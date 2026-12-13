using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Brazilian Açaí Cyanidin Anthocyanins Dermal Director.
    /// Simulates intense antioxidant replenishment utilizing pure Amazonian Açaí berry cyanidin-3-glucoside anthocyanins and procyanidins:
    /// Shields cutaneous cellular mitochondria from solar-thermal oxidation (+85%), halts trans-epidermal water loss (-65%), and imparts a radiant deep violet-indigo satin luster.
    /// </summary>
    public class PostRaceBrazilianAcaiAnthocyaninDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct BrazilianAcaiState
        {
            public float mitochondrialAntioxidantBoostPct;// +85.0%
            public float transEpidermalWaterLossDropPct;  // -65.0%
            public float violetIndigoSatinLuster01;      // 0.98
            public bool isAcaiTreatmentActive;
            public string acaiClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Brazilian açaí dermal therapy.
        /// </summary>
        public static BrazilianAcaiState EvaluateAcaiTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float anti = 50.0f + ((mins / 30.0f) * 35.0f);   // Up to +85%
            float tewl = 35.0f + ((mins / 30.0f) * 30.0f);   // Up to -65%
            float luster = 0.75f + ((mins / 30.0f) * 0.23f); // Up to 0.98

            string summary = $"BRAZILIAN AÇAÍ BERRY WRAP: {mins} Mins | Photo-Defense: +{anti:F0}% | TEWL Retention: -{tewl:F0}% | Indigo Sheen: {luster * 100:F0}%";

            return new BrazilianAcaiState
            {
                mitochondrialAntioxidantBoostPct = anti,
                transEpidermalWaterLossDropPct = tewl,
                violetIndigoSatinLuster01 = luster,
                isAcaiTreatmentActive = true,
                acaiClinicalSummary = summary
            };
        }
    }
}
