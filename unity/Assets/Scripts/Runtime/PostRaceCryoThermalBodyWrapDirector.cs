using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Cryo-Thermal Menthol Body Wrap & Muscle Edema Compression Director.
    /// Simulates celebrity full-body athletic recovery: Elastic compression wraps infused with crystalline
    /// menthol & sea minerals, peripheral vasoconstriction, -55% post-race edema swelling reduction, and cooling dermal sheen.
    /// </summary>
    public class PostRaceCryoThermalBodyWrapDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct CryoWrapState
        {
            public float edemaSwellingReductionPct;// -55.0%
            public float cryoThermalCooling01;   // 0.0 to 0.90
            public float lymphaticFlushBoostPct; // +45.0%
            public bool isWrapActive;
            public string cryoWrapClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of cryo-thermal body wrap compression.
        /// </summary>
        public static CryoWrapState EvaluateCryoWrap(
            int wrapDurationMinutes,
            bool isWrapActive = true)
        {
            if (!isWrapActive)
            {
                return new CryoWrapState
                {
                    edemaSwellingReductionPct = 0.0f,
                    cryoThermalCooling01 = 0.10f,
                    lymphaticFlushBoostPct = 0.0f,
                    isWrapActive = false,
                    cryoWrapClinicalSummary = "CRYO-WRAP REMOVED: Dermis restored & systemic swelling resolved."
                };
            }

            int mins = Mathf.Clamp(wrapDurationMinutes, 10, 30);
            float swelling = 25.0f + ((mins / 30.0f) * 30.0f); // Up to -55%
            float cooling = 0.40f + ((mins / 30.0f) * 0.50f);  // Up to 0.90
            float lymph = 20.0f + ((mins / 30.0f) * 25.0f);    // Up to +45%

            string summary = $"CRYO-THERMAL BODY WRAP: {mins} Mins | Swelling: -{swelling:F0}% | Cryo-Cooling: {cooling * 100:F0}% | Lymphatic Flush: +{lymph:F0}%";

            return new CryoWrapState
            {
                edemaSwellingReductionPct = swelling,
                cryoThermalCooling01 = cooling,
                lymphaticFlushBoostPct = lymph,
                isWrapActive = true,
                cryoWrapClinicalSummary = summary
            };
        }
    }
}
