using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Madagascar Vanilla Oleoresin & Tamanu Dermal Director.
    /// Simulates exotic restorative botanical care combining authentic Madagascar Bourbon vanilla oleoresin and cold-pressed Calophyllum inophyllum (Tamanu) oil:
    /// Accelerates track abrasion micro-repair (+80%), soothes sun/wind-induced erythema (-55%), and imparts a warm bourbon amber satiny sheen.
    /// </summary>
    public class PostRaceMadagascarVanillaTamanuDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct MadagascarVanillaState
        {
            public float abrasionMicroRepairBoostPct;  // +80.0%
            public float erythemaSootheDefensePct;     // +55.0%
            public float warmBourbonAmberSatinGlow01;  // 0.97
            public bool isVanillaTamanuTreatmentActive;
            public string vanillaTamanuClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Madagascar vanilla and tamanu balm treatment.
        /// </summary>
        public static MadagascarVanillaState EvaluateVanillaTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float repair = 45.0f + ((mins / 30.0f) * 35.0f); // Up to +80%
            float soothe = 25.0f + ((mins / 30.0f) * 30.0f); // Up to +55%
            float amber = 0.70f + ((mins / 30.0f) * 0.27f);  // Up to 0.97

            string summary = $"MADAGASCAR VANILLA & TAMANU BALM: {mins} Mins | Micro-Repair: +{repair:F0}% | Erythema Soothe: +{soothe:F0}% | Bourbon Sheen: {amber * 100:F0}%";

            return new MadagascarVanillaState
            {
                abrasionMicroRepairBoostPct = repair,
                erythemaSootheDefensePct = soothe,
                warmBourbonAmberSatinGlow01 = amber,
                isVanillaTamanuTreatmentActive = true,
                vanillaTamanuClinicalSummary = summary
            };
        }
    }
}
