using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Sublingual NAD+ Liposomal & SIRT1 Mitochondrial Service.
    /// Manages clinical bio-energetic NAD+ restoration using pharmaceutical sublingual liposomal Nicotinamide Adenine Dinucleotide:
    /// Upregulates intracellular NAD+/NADH ratios (+45%), activates mitochondrial SIRT1 sirtuins (+40%), and restores peak ATP oxidative phosphorylation.
    /// </summary>
    public class AthleticSublingualNadPlusMitochondrialService : MonoBehaviour
    {
        [System.Serializable]
        public struct NadPlusState
        {
            public float cellularNadNadhRatioBoostPct;// +45.0%
            public float sirt1MitochondrialActivationPct;// +40.0%
            public float atpPhosphorylationBoostPct;   // +35.0%
            public bool isNadProtocolActive;
            public string nadClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of sublingual NAD+ mitochondrial protocol.
        /// </summary>
        public static NadPlusState EvaluateNadProtocol(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 1, 8);
            float nad = 20.0f + ((weeks / 8.0f) * 25.0f);   // Up to +45%
            float sirt = 18.0f + ((weeks / 8.0f) * 22.0f);  // Up to +40%
            float atp = 15.0f + ((weeks / 8.0f) * 20.0f);   // Up to +35%

            string report = $"SUBLINGUAL NAD+ CLINIC: {weeks} Weeks | NAD+/NADH: +{nad:F0}% | SIRT1 Activation: +{sirt:F0}% | ATP Output: +{atp:F0}%";

            return new NadPlusState
            {
                cellularNadNadhRatioBoostPct = nad,
                sirt1MitochondrialActivationPct = sirt,
                atpPhosphorylationBoostPct = atp,
                isNadProtocolActive = true,
                nadClinicalReport = report
            };
        }
    }
}
