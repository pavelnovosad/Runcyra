using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Mesenchymal Exosome Nano-Infusion & Tendon Collagen Service.
    /// Manages clinical regenerative exosome protocols utilizing purified mesenchymal stem cell (MSC) secretome nanovesicles:
    /// Stimulates tenocyte collagen fibril remodeling (+85%), downregulates NF-kB inflammatory cascades, and cuts soft-tissue recovery turnaround by -75%.
    /// </summary>
    public class AthleticMesenchymalExosomeRejuvenationService : MonoBehaviour
    {
        [System.Serializable]
        public struct MesenchymalExosomeState
        {
            public float tendonCollagenRemodelingBoostPct;// +85.0%
            public float softTissueRecoverySpeedupPct;   // +75.0%
            public float inflammatoryCascadeReductionPct;// -80.0%
            public bool isExosomeProtocolActive;
            public string exosomeClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of mesenchymal stem cell exosome therapy.
        /// </summary>
        public static MesenchymalExosomeState EvaluateExosomeTreatment(
            int treatmentWeeks)
        {
            int weeks = Mathf.Clamp(treatmentWeeks, 1, 6);
            float collagen = 45.0f + ((weeks / 6.0f) * 40.0f); // Up to +85%
            float speedup = 40.0f + ((weeks / 6.0f) * 35.0f);  // Up to +75%
            float inflame = 45.0f + ((weeks / 6.0f) * 35.0f);  // Up to -80%

            string report = $"MSC EXOSOME CLINIC: {weeks} Weeks | Tendon Remodeling: +{collagen:F0}% | Recovery Speed: +{speedup:F0}% | Anti-Inflammatory: -{inflame:F0}%";

            return new MesenchymalExosomeState
            {
                tendonCollagenRemodelingBoostPct = collagen,
                softTissueRecoverySpeedupPct = speedup,
                inflammatoryCascadeReductionPct = inflame,
                isExosomeProtocolActive = true,
                exosomeClinicalReport = report
            };
        }
    }
}
