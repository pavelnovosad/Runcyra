using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Cardiomyocyte Mitochondrial ATP & Left Ventricular Stroke Volume Service.
    /// Manages clinical cardiac cellular conditioning using pulsed electromagnetic field therapy and ubiquinol liposomes:
    /// Enhances cardiomyocyte mitochondrial ATP synthesis (+40%), increases left ventricular stroke volume (+35%), and optimizes peak oxygen uptake delivery.
    /// </summary>
    public class AthleticCardiomyocyteMitochondrialEnhancementService : MonoBehaviour
    {
        [System.Serializable]
        public struct CardiomyocyteState
        {
            public float cardiacAtpSynthesisBoostPct; // +40.0%
            public float strokeVolumeEfficiencyBoostPct;// +35.0%
            public float restingHeartRateReductionBpm; // -8 bpm
            public bool isCardioProtocolActive;
            public string cardioClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of cardiomyocyte mitochondrial therapy.
        /// </summary>
        public static CardiomyocyteState EvaluateCardioSession(
            int protocolWeeks)
        {
            int weeks = Mathf.Clamp(protocolWeeks, 2, 8);
            float atp = 20.0f + ((weeks / 8.0f) * 20.0f);     // Up to +40%
            float stroke = 15.0f + ((weeks / 8.0f) * 20.0f);  // Up to +35%
            float rhr = 3.0f + ((weeks / 8.0f) * 5.0f);       // Up to -8 bpm

            string report = $"CARDIOMYOCYTE PROTOCOL: {weeks} Weeks | Cardiac ATP: +{atp:F0}% | Stroke Volume: +{stroke:F0}% | Resting HR: -{rhr:F0} BPM";

            return new CardiomyocyteState
            {
                cardiacAtpSynthesisBoostPct = atp,
                strokeVolumeEfficiencyBoostPct = stroke,
                restingHeartRateReductionBpm = rhr,
                isCardioProtocolActive = true,
                cardioClinicalReport = report
            };
        }
    }
}
