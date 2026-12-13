using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Liposomal Hydroxytyrosol Olive Polyphenol Service.
    /// Manages clinical cardiovascular and lipid protection protocols utilizing pharmaceutical liposomal Hydroxytyrosol (from extra-virgin olive fruit):
    /// Protects circulating LDL from oxidative degradation (+85%), stimulates endothelial flow-mediated dilation (+45%), and quenches cellular lipid peroxides (-70%).
    /// </summary>
    public class AthleticHydroxytyrosolPolyphenolService : MonoBehaviour
    {
        [System.Serializable]
        public struct HydroxytyrosolState
        {
            public float ldlOxidationResistancePct;    // +85.0%
            public float endothelialFmdBoostPct;       // +45.0%
            public float lipidPeroxideQuenchingPct;    // +70.0%
            public bool isHydroxytyrosolActive;
            public string hydroxytyrosolClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of liposomal Hydroxytyrosol therapy.
        /// </summary>
        public static HydroxytyrosolState EvaluateHydroxytyrosolProtocol(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 1, 8);
            float ldl = 45.0f + ((weeks / 8.0f) * 40.0f);   // Up to +85%
            float fmd = 20.0f + ((weeks / 8.0f) * 25.0f);   // Up to +45%
            float per = 35.0f + ((weeks / 8.0f) * 35.0f);   // Up to +70%

            string report = $"HYDROXYTYROSOL THERAPY: {weeks} Weeks | LDL Defense: +{ldl:F0}% | FMD Flow: +{fmd:F0}% | Peroxide Drop: -{per:F0}%";

            return new HydroxytyrosolState
            {
                ldlOxidationResistancePct = ldl,
                endothelialFmdBoostPct = fmd,
                lipidPeroxideQuenchingPct = per,
                isHydroxytyrosolActive = true,
                hydroxytyrosolClinicalReport = report
            };
        }
    }
}
