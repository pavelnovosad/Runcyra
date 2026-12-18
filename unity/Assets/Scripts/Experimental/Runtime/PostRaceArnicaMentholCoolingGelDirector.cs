using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Arnica Montana & Menthol Cryo-Cooling Gel Dermal Director.
    /// Simulates multi-event athletic recovery massage: Topical botanical Arnica Montana & crystalline menthol
    /// gel application across calves, hamstrings, and lumbar erectors, cryo-tingling sensation, and soothing gel sheen.
    /// </summary>
    public class PostRaceArnicaMentholCoolingGelDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ArnicaCoolingGelState
        {
            public float gelCoverageRatio01;     // 0.0 to 0.95
            public float mentholCryoTingling01;  // 0.0 to 0.90
            public float muscleSpasmReliefPct;   // +45.0%
            public bool isGelAbsorbed;
            public string arnicaGelClinicalLog;
        }

        /// <summary>
        /// Pure static calculation of arnica menthol gel absorption and muscle relief.
        /// </summary>
        public static ArnicaCoolingGelState EvaluateArnicaGel(
            float gelMassGrams,
            bool isFullyAbsorbed = false)
        {
            if (isFullyAbsorbed)
            {
                return new ArnicaCoolingGelState
                {
                    gelCoverageRatio01 = 0.10f,
                    mentholCryoTingling01 = 0.35f,
                    muscleSpasmReliefPct = 45.0f,
                    isGelAbsorbed = true,
                    arnicaGelClinicalLog = "ARNICA GEL FULLY ABSORBED: Deep myofascial tension relaxed & micro-trauma soothed."
                };
            }

            float coverage = Mathf.Clamp01(gelMassGrams / 30.0f * 0.95f);
            float tingling = coverage * 0.90f;
            float relief = coverage * 45.0f;

            string log = $"ARNICA CRYO-GEL (Menthol): {coverage * 100:F0}% Dermal Sheen | Cryo-Tingle: {tingling * 100:F0}% | Spasm Relief: +{relief:F0}%";

            return new ArnicaCoolingGelState
            {
                gelCoverageRatio01 = coverage,
                mentholCryoTingling01 = tingling,
                muscleSpasmReliefPct = relief,
                isGelAbsorbed = false,
                arnicaGelClinicalLog = log
            };
        }
    }
}
