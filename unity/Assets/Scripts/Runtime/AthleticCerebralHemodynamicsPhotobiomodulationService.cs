using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Transcranial 810nm Photobiomodulation Cerebral Hemodynamics Service.
    /// Manages clinical transcranial photobiomodulation (tPBM 810nm NIR) targeting the prefrontal cortex:
    /// Boosts cerebral cytochrome c oxidase activity (+35% prefrontal blood flow), enhances executive focus under pressure, and reduces mental burnout (-60%).
    /// </summary>
    public class AthleticCerebralHemodynamicsPhotobiomodulationService : MonoBehaviour
    {
        [System.Serializable]
        public struct CerebralPbmState
        {
            public float nirWavelengthNm;             // 810.0 nm
            public float prefrontalCerebralFlowBoostPct;// +35.0%
            public float cognitiveBurnoutReductionPct;// -60.0%
            public bool isCerebralPbmActive;
            public string cerebralPbmClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of transcranial photobiomodulation therapy.
        /// </summary>
        public static CerebralPbmState EvaluateCerebralPbm(
            int sessionDurationMinutes,
            float wavelengthNm = 810.0f)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 10, 30);
            float flow = 20.0f + ((mins / 30.0f) * 15.0f);    // Up to +35%
            float burnout = 30.0f + ((mins / 30.0f) * 30.0f); // Up to -60%

            string report = $"tPBM CEREBRAL CLINIC ({wavelengthNm:F0}nm NIR): {mins} Mins | Prefrontal Flow: +{flow:F0}% | Cognitive Burnout: -{burnout:F0}%";

            return new CerebralPbmState
            {
                nirWavelengthNm = wavelengthNm,
                prefrontalCerebralFlowBoostPct = flow,
                cognitiveBurnoutReductionPct = burnout,
                isCerebralPbmActive = true,
                cerebralPbmClinicalReport = report
            };
        }
    }
}
