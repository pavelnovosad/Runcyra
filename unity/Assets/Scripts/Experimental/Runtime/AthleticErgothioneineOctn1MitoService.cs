using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Liposomal L-Ergothioneine & OCTN1 Mitochondrial Service.
    /// Manages clinical cytoprotective protocols utilizing pharmaceutical liposomal L-Ergothioneine (EGT) actively imported via the SLC22A4/OCTN1 transporter:
    /// Accumulates specifically in high-stress mitochondria to neutralize peroxynitrite and hydroxyl radicals (+85%), prevents telomere attrition, and enhances myocellular longevity (+45%).
    /// </summary>
    public class AthleticErgothioneineOctn1MitoService : MonoBehaviour
    {
        [System.Serializable]
        public struct ErgothioneineMitoState
        {
            public float octn1TransporterUptakePct;   // +85.0%
            public float peroxynitriteNeutralizationPct;// +80.0%
            public float myocellularLongevityBoostPct;// +45.0%
            public bool isErgothioneineProtocolActive;
            public string ergothioneineClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of liposomal ergothioneine OCTN1 therapy.
        /// </summary>
        public static ErgothioneineMitoState EvaluateErgothioneineProtocol(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 1, 8);
            float octn1 = 45.0f + ((weeks / 8.0f) * 40.0f); // Up to +85%
            float peroxy = 40.0f + ((weeks / 8.0f) * 40.0f);// Up to +80%
            float longv = 20.0f + ((weeks / 8.0f) * 25.0f); // Up to +45%

            string report = $"L-ERGOTHIONEINE & OCTN1: {weeks} Weeks | OCTN1 Pool: +{octn1:F0}% | Peroxynitrite Shield: +{peroxy:F0}% | Longevity: +{longv:F0}%";

            return new ErgothioneineMitoState
            {
                octn1TransporterUptakePct = octn1,
                peroxynitriteNeutralizationPct = peroxy,
                myocellularLongevityBoostPct = longv,
                isErgothioneineProtocolActive = true,
                ergothioneineClinicalReport = report
            };
        }
    }
}
