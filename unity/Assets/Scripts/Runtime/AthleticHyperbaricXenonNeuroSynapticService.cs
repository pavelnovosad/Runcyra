using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Hyperbaric Xenon (1.5 ATA) Neuro-Synaptic Service.
    /// Manages medical-grade hyperbaric xenon gas micro-infusion (1.5 ATA chamber pressure, 30% Xe/70% O2):
    /// Stimulates NMDA-receptor neuroprotection, accelerates synaptic plasticity (+45%), sharpens motor reflexes under fatigue (+40%), and relieves central nervous exhaustion (-70%).
    /// </summary>
    public class AthleticHyperbaricXenonNeuroSynapticService : MonoBehaviour
    {
        [System.Serializable]
        public struct HyperbaricXenonState
        {
            public float chamberPressureAta;         // 1.5 ATA
            public float synapticPlasticityBoostPct;  // +45.0%
            public float motorReflexSharpnessBoostPct;// +40.0%
            public float centralFatigueReliefPct;     // +70.0%
            public bool isHyperbaricXenonActive;
            public string xenonClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of hyperbaric xenon neuro-synaptic therapy.
        /// </summary>
        public static HyperbaricXenonState EvaluateHyperbaricXenon(
            int sessionDurationMinutes,
            float pressureAta = 1.5f)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 20, 60);
            float plasticity = 25.0f + ((mins / 60.0f) * 20.0f); // Up to +45%
            float reflex = 20.0f + ((mins / 60.0f) * 20.0f);     // Up to +40%
            float fatigue = 35.0f + ((mins / 60.0f) * 35.0f);    // Up to +70%

            string report = $"HYPERBARIC XENON ({pressureAta:F1} ATA): {mins} Mins | Synaptic Plasticity: +{plasticity:F0}% | Reflex Sharpness: +{reflex:F0}% | CNS Reset: +{fatigue:F0}%";

            return new HyperbaricXenonState
            {
                chamberPressureAta = pressureAta,
                synapticPlasticityBoostPct = plasticity,
                motorReflexSharpnessBoostPct = reflex,
                centralFatigueReliefPct = fatigue,
                isHyperbaricXenonActive = true,
                xenonClinicalReport = report
            };
        }
    }
}
