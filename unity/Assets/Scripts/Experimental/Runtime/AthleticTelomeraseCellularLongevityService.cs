using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Telomerase Activation & Senescent Cell Clearance Longevity Service.
    /// Manages clinical genetic longevity protocols combining cycloastragenol liposomes and deep pulsed infrared cellular therapy:
    /// Upregulates telomerase reverse transcriptase (+35%), clears senescent zombie cells (-70%), and restores peak youthful biological regeneration.
    /// </summary>
    public class AthleticTelomeraseCellularLongevityService : MonoBehaviour
    {
        [System.Serializable]
        public struct TelomeraseState
        {
            public float telomeraseActivityBoostPct; // +35.0%
            public float senescentCellClearancePct;  // +70.0%
            public float biologicalAgeRejuvenationYears;// -4.5 Years
            public bool isLongevityProtocolActive;
            public string telomeraseClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of telomerase and cellular longevity therapy.
        /// </summary>
        public static TelomeraseState EvaluateTelomeraseProtocol(
            int protocolMonths)
        {
            int months = Mathf.Clamp(protocolMonths, 1, 12);
            float telomerase = 15.0f + ((months / 12.0f) * 20.0f); // Up to +35%
            float senescent = 35.0f + ((months / 12.0f) * 35.0f);  // Up to +70%
            float age = 1.0f + ((months / 12.0f) * 3.5f);          // Up to -4.5 Years

            string report = $"TELOMERASE CLINIC: {months} Months | Telomerase: +{telomerase:F0}% | Senescent Clearance: +{senescent:F0}% | Rejuvenation: -{age:F1} Yrs";

            return new TelomeraseState
            {
                telomeraseActivityBoostPct = telomerase,
                senescentCellClearancePct = senescent,
                biologicalAgeRejuvenationYears = age,
                isLongevityProtocolActive = true,
                telomeraseClinicalReport = report
            };
        }
    }
}
