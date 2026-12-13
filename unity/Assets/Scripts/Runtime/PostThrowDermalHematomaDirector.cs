using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Throw Dermal Micro-Hematoma & Ice Compression Therapy Director.
    /// Simulates authentic athletic epidermal contusions and micro-vascular bruising:
    /// Forearm and thigh impact hematomas from implement catches and hurdle hits, cryo ice pack compression, and progressive sub-surface discoloration fading.
    /// </summary>
    public class PostThrowDermalHematomaDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct DermalHematomaState
        {
            public float bruiseDiscolorationSeverity01;// 0.0 to 0.85
            public bool isCryoIcePackApplied;
            public float swellingReductionPct;       // e.g. 60.0%
            public string hematomaClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of dermal hematoma contusions and cryo ice therapy.
        /// </summary>
        public static DermalHematomaState EvaluateHematoma(
            float impactForceJoules,
            bool applyCryoIcePack = false)
        {
            if (applyCryoIcePack)
            {
                return new DermalHematomaState
                {
                    bruiseDiscolorationSeverity01 = 0.15f,
                    isCryoIcePackApplied = true,
                    swellingReductionPct = 60.0f,
                    hematomaClinicalSummary = "CRYO ICE PACK APPLIED: Vasoconstriction active & swelling reduced by 60%."
                };
            }

            float severity = Mathf.Clamp01(impactForceJoules / 150.0f * 0.85f);
            string summary = $"DERMAL CONTUSION: {severity * 100:F0}% Sub-Surface Bruising [UNTREATED SWELLING]";

            return new DermalHematomaState
            {
                bruiseDiscolorationSeverity01 = severity,
                isCryoIcePackApplied = false,
                swellingReductionPct = 0.0f,
                hematomaClinicalSummary = summary
            };
        }
    }
}
