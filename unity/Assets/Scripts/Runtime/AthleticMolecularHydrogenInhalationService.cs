using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Molecular Hydrogen (H2) Inhalation & Hydroxyl Scavenging Service.
    /// Manages clinical molecular hydrogen inhalation (4.0% H2/O2 medical gas mix) for selective free radical neutralization:
    /// Selectively scavenges cytotoxic hydroxyl radicals (•OH, -75%), reduces oxidative muscular damage, and accelerates lactate clearance (+50%).
    /// </summary>
    public class AthleticMolecularHydrogenInhalationService : MonoBehaviour
    {
        [System.Serializable]
        public struct MolecularHydrogenState
        {
            public float hydrogenGasConcentrationPct;// 4.0%
            public float hydroxylRadicalReductionPct;// -75.0%
            public float lactateClearanceSpeedupPct; // +50.0%
            public bool isHydrogenTherapyActive;
            public string hydrogenClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of molecular hydrogen inhalation therapy.
        /// </summary>
        public static MolecularHydrogenState EvaluateHydrogenInhalation(
            int sessionDurationMinutes,
            float h2ConcentrationPct = 4.0f)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 15, 45);
            float radical = 40.0f + ((mins / 45.0f) * 35.0f); // Up to -75%
            float lactate = 25.0f + ((mins / 45.0f) * 25.0f); // Up to +50%

            string report = $"MOLECULAR HYDROGEN INHALATION ({h2ConcentrationPct:F1}% H2): {mins} Mins | Hydroxyl Scavenging: -{radical:F0}% | Lactate Clearance: +{lactate:F0}%";

            return new MolecularHydrogenState
            {
                hydrogenGasConcentrationPct = h2ConcentrationPct,
                hydroxylRadicalReductionPct = radical,
                lactateClearanceSpeedupPct = lactate,
                isHydrogenTherapyActive = true,
                hydrogenClinicalReport = report
            };
        }
    }
}
