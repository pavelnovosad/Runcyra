using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Liposomal Apigenin & CD38 NAD+ Preservation Service.
    /// Manages clinical bioflavonoid NAD+ salvage protocols utilizing pure liposomal Apigenin (from Chamomile/Matricaria):
    /// Inhibits the NAD-consuming CD38 ecto-enzyme (+80% NAD+ conservation), activates mitochondrial sirtuin SIRT3 deacetylases (+40%), and optimizes endurance bioenergetics.
    /// </summary>
    public class AthleticApigeninCd38InhibitionService : MonoBehaviour
    {
        [System.Serializable]
        public struct ApigeninCd38State
        {
            public float cd38EnzymeInhibitionPct;    // +80.0%
            public float cellularNadConservationPct; // +75.0%
            public float sirt3MitochondrialBoostPct; // +40.0%
            public bool isApigeninProtocolActive;
            public string apigeninClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of liposomal apigenin CD38 inhibition therapy.
        /// </summary>
        public static ApigeninCd38State EvaluateApigeninProtocol(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 1, 8);
            float cd38 = 45.0f + ((weeks / 8.0f) * 35.0f);  // Up to +80%
            float nad = 40.0f + ((weeks / 8.0f) * 35.0f);   // Up to +75%
            float sirt3 = 20.0f + ((weeks / 8.0f) * 20.0f); // Up to +40%

            string report = $"APIGENIN CD38 INHIBITOR: {weeks} Weeks | CD38 Blockade: +{cd38:F0}% | NAD+ Salvage: +{nad:F0}% | SIRT3 Vigor: +{sirt3:F0}%";

            return new ApigeninCd38State
            {
                cd38EnzymeInhibitionPct = cd38,
                cellularNadConservationPct = nad,
                sirt3MitochondrialBoostPct = sirt3,
                isApigeninProtocolActive = true,
                apigeninClinicalReport = report
            };
        }
    }
}
