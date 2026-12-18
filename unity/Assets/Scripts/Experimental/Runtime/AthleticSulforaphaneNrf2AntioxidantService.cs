using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Liposomal Sulforaphane Nrf2 Phase-II Enzyme Service.
    /// Manages clinical Phase-II antioxidant gene upregulation utilizing stabilized liposomal Sulforaphane (from broccoli sprout isothiocyanates):
    /// Triggers nuclear translocation of the Nrf2 master transcription factor (+85%), upregulates heme oxygenase-1 (HO-1) and glutathione synthesis (+80%), and diminishes systemic inflammation (-70%).
    /// </summary>
    public class AthleticSulforaphaneNrf2AntioxidantService : MonoBehaviour
    {
        [System.Serializable]
        public struct SulforaphaneNrf2State
        {
            public float nrf2NuclearTranslocationPct;  // +85.0%
            public float ho1GlutathioneEnzymeBoostPct; // +80.0%
            public float systemicInflammationDropPct;  // -70.0%
            public bool isSulforaphaneProtocolActive;
            public string sulforaphaneClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of liposomal Sulforaphane therapy.
        /// </summary>
        public static SulforaphaneNrf2State EvaluateSulforaphaneProtocol(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 1, 8);
            float nrf2 = 45.0f + ((weeks / 8.0f) * 40.0f);   // Up to +85%
            float ho1 = 40.0f + ((weeks / 8.0f) * 40.0f);    // Up to +80%
            float drop = 35.0f + ((weeks / 8.0f) * 35.0f);   // Up to -70%

            string report = $"SULFORAPHANE NRF2 ACTIVATION: {weeks} Weeks | Nrf2 Activity: +{nrf2:F0}% | HO-1/GSH Enzymes: +{ho1:F0}% | Inflammation: -{drop:F0}%";

            return new SulforaphaneNrf2State
            {
                nrf2NuclearTranslocationPct = nrf2,
                ho1GlutathioneEnzymeBoostPct = ho1,
                systemicInflammationDropPct = drop,
                isSulforaphaneProtocolActive = true,
                sulforaphaneClinicalReport = report
            };
        }
    }
}
