using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Pulsed Electromagnetic Field (PEMF) Cellular Regeneration Service.
    /// Manages the team's clinical PEMF therapy beds: Low-frequency pulsed electromagnetic field induction (50 Hz),
    /// +30% accelerated micro-fracture bone density healing, enhanced cellular ATP synthesis, and -40% delayed onset muscle soreness (DOMS).
    /// </summary>
    public class AthleticPulsedElectromagneticFieldService : MonoBehaviour
    {
        [System.Serializable]
        public struct PemfTherapyState
        {
            public float pemfFrequencyHz;        // 50.0 Hz
            public float boneMicrofractureHealingBoostPct;// +30.0%
            public float musculoskeletalSorenessReductionPct;// -40.0%
            public bool isCellularPemfSessionActive;
            public string pemfTreatmentLog;
        }

        /// <summary>
        /// Pure static calculation of PEMF cellular stimulation and bone recovery.
        /// </summary>
        public static PemfTherapyState EvaluatePemfTherapy(
            int sessionMinutes)
        {
            int mins = Mathf.Clamp(sessionMinutes, 15, 60);
            float boneHealing = 15.0f + ((mins / 60.0f) * 15.0f); // Up to +30%
            float soreness = 20.0f + ((mins / 60.0f) * 20.0f);   // Up to -40%

            string log = $"PEMF CELLULAR THERAPY (50 Hz): {mins} Mins Induction | Bone Density Healing: +{boneHealing:F0}% | DOMS Reduction: -{soreness:F0}%";

            return new PemfTherapyState
            {
                pemfFrequencyHz = 50.0f,
                boneMicrofractureHealingBoostPct = boneHealing,
                musculoskeletalSorenessReductionPct = soreness,
                isCellularPemfSessionActive = true,
                pemfTreatmentLog = log
            };
        }
    }
}
