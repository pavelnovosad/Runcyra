using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Swiss Glacier Water & Dissolved Oxygen Serum Director.
    /// Simulates cryogenic dermal recovery using Swiss alpine glacier water and 95% dissolved oxygen nano-bubbles:
    /// Enhances cutaneous capillary micro-circulation (+65%), cools post-race thermal heat shock (-45% inflammation), and bestows glacial crystal skin clarity.
    /// </summary>
    public class PostRaceSwissGlacierOxygenSerumDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct GlacierSerumState
        {
            public float microCirculationBoostPct;// +65.0%
            public float thermalInflammationReductionPct;// -45.0%
            public float glacialCrystalClarity01; // 0.94
            public bool isGlacierOxygenSerumActive;
            public string glacierClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Swiss glacier oxygen serum efficacy.
        /// </summary>
        public static GlacierSerumState EvaluateGlacierTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float circulation = 35.0f + ((mins / 30.0f) * 30.0f); // Up to +65%
            float inflammation = 20.0f + ((mins / 30.0f) * 25.0f);// Up to -45%
            float clarity = 0.65f + ((mins / 30.0f) * 0.29f);     // Up to 0.94

            string summary = $"SWISS GLACIER OXYGEN SERUM: {mins} Mins | Micro-circulation: +{circulation:F0}% | Inflammation: -{inflammation:F0}% | Clarity: {clarity * 100:F0}%";

            return new GlacierSerumState
            {
                microCirculationBoostPct = circulation,
                thermalInflammationReductionPct = inflammation,
                glacialCrystalClarity01 = clarity,
                isGlacierOxygenSerumActive = true,
                glacierClinicalSummary = summary
            };
        }
    }
}
