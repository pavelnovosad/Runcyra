using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Medical Xenon Gas (Xe/O2) Neuro-Priming & NMDA Protection Service.
    /// Manages the team's clinical noble gas neuro-protection chambers (30% Xenon / 70% Oxygen mix):
    /// Potent NMDA receptor antagonism, +50% cognitive reaction time resilience under supreme physical exhaustion, and -45% central nervous neuro-inflammation.
    /// </summary>
    public class AthleticXenonGasNeuroPrimingService : MonoBehaviour
    {
        [System.Serializable]
        public struct XenonGasNeuroState
        {
            public float xenonGasConcentrationPct;// 30.0%
            public float cognitiveResilienceBoostPct;// +50.0%
            public float neuroInflammationReductionPct;// -45.0%
            public bool isNeuroPrimingActive;
            public string xenonClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of medical xenon neuro-priming efficacy.
        /// </summary>
        public static XenonGasNeuroState EvaluateXenonSession(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 15, 45);
            float cognitive = 25.0f + ((mins / 45.0f) * 25.0f); // Up to +50%
            float neuroInf = 20.0f + ((mins / 45.0f) * 25.0f);  // Up to -45%

            string report = $"XENON NEURO-PRIMING (30% Xe Mix): {mins} Mins Inhalation | Cognitive Resilience: +{cognitive:F0}% | Neuro-Inflammation: -{neuroInf:F0}%";

            return new XenonGasNeuroState
            {
                xenonGasConcentrationPct = 30.0f,
                cognitiveResilienceBoostPct = cognitive,
                neuroInflammationReductionPct = neuroInf,
                isNeuroPrimingActive = true,
                xenonClinicalReport = report
            };
        }
    }
}
