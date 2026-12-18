using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Transcutaneous Vagus Nerve (tVNS) & Microcurrent (MENS) Service.
    /// Manages clinical non-invasive transcutaneous auricular vagus nerve stimulation (25 Hz) and microcurrent therapy:
    /// Induces rapid parasympathetic autonomic rebound, elevates Heart Rate Variability (+55% HRV), and downregulates systemic sympathetic stress.
    /// </summary>
    public class AthleticVagusNerveMicrocurrentRecoveryService : MonoBehaviour
    {
        [System.Serializable]
        public struct VagusMicrocurrentState
        {
            public float vagusStimulationFrequencyHz;// 25.0 Hz
            public float heartRateVariabilityBoostPct;// +55.0%
            public float sympatheticStressReductionPct;// -60.0%
            public bool isParasympatheticReboundActive;
            public string vagusClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of vagus nerve and microcurrent therapy.
        /// </summary>
        public static VagusMicrocurrentState EvaluateVagusSession(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 10, 30);
            float hrv = 30.0f + ((mins / 30.0f) * 25.0f);     // Up to +55%
            float stress = 35.0f + ((mins / 30.0f) * 25.0f);  // Up to -60%

            string report = $"tVNS VAGUS CLINIC (25 Hz Auricular): {mins} Mins | HRV Boost: +{hrv:F0}% | Stress Downregulation: -{stress:F0}%";

            return new VagusMicrocurrentState
            {
                vagusStimulationFrequencyHz = 25.0f,
                heartRateVariabilityBoostPct = hrv,
                sympatheticStressReductionPct = stress,
                isParasympatheticReboundActive = true,
                vagusClinicalReport = report
            };
        }
    }
}
