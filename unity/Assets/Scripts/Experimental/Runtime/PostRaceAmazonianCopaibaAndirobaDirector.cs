using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Amazonian Copaiba Resin & Andiroba Oil Dermal Director.
    /// Simulates rainforest botanical deep-tissue anti-inflammatory soothing using wild Amazonian Copaiba resin (beta-caryophyllene) and Andiroba seed oil:
    /// Activates CB2 cannabinoid anti-inflammatory pathways (+80%), relieves deep tendon strain (-60%), and leaves a rich mahogany amber satiny sheen.
    /// </summary>
    public class PostRaceAmazonianCopaibaAndirobaDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct AmazonianCopaibaState
        {
            public float cb2AntiInflammatoryBoostPct; // +80.0%
            public float deepTendonSorenessReliefPct;  // +60.0%
            public float mahoganyAmberSatinGlow01;    // 0.97
            public bool isCopaibaTreatmentActive;
            public string copaibaClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Amazonian copaiba and andiroba therapy.
        /// </summary>
        public static AmazonianCopaibaState EvaluateCopaibaTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float cb2 = 45.0f + ((mins / 30.0f) * 35.0f);    // Up to +80%
            float soreness = 30.0f + ((mins / 30.0f) * 30.0f);// Up to +60%
            float glow = 0.70f + ((mins / 30.0f) * 0.27f);   // Up to 0.97

            string summary = $"AMAZONIAN COPAIBA & ANDIROBA WRAP: {mins} Mins | CB2 Pathway: +{cb2:F0}% | Tendon Relief: +{soreness:F0}% | Mahogany Sheen: {glow * 100:F0}%";

            return new AmazonianCopaibaState
            {
                cb2AntiInflammatoryBoostPct = cb2,
                deepTendonSorenessReliefPct = soreness,
                mahoganyAmberSatinGlow01 = glow,
                isCopaibaTreatmentActive = true,
                copaibaClinicalSummary = summary
            };
        }
    }
}
