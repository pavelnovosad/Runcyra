using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Pre-Race Hyper-Oxygenation & Blood Lactate Buffering Protocol Engine.
    /// Manages physiological warm-up priming: Sodium Bicarbonate acid buffer (+12% late-race acidosis resistance),
    /// Hyperoxic pre-breathing (+3.5% arterial SpO2 saturation), and Post-Activation Potentiation (PAP) jump priming.
    /// </summary>
    public class PreRaceOxygenationBufferingService : MonoBehaviour
    {
        [System.Serializable]
        public struct PreRacePrimingProfile
        {
            public float bloodPhLevel;           // Normal: 7.38 to 7.48 (buffered)
            public float arterialOxygenSatPct;   // 97.0% to 99.8% SpO2
            public float neuromuscularPapBonusPct;// +0.0% to +5.2% starting block explosiveness
            public float lateRaceAcidosisDelayPct;// +0.0% to +14.0% fatigue delay
            public float overallReadinessIndex01;// 0.0 to 1.0
            public string protocolSummary;
        }

        /// <summary>
        /// Pure static evaluation of pre-race buffering and priming protocols.
        /// </summary>
        public static PreRacePrimingProfile EvaluatePriming(
            bool usedBicarbonateBuffer,
            bool usedHyperoxicMask,
            bool performedPapJumps)
        {
            float ph = 7.38f + (usedBicarbonateBuffer ? 0.08f : 0.0f);
            float spo2 = 97.2f + (usedHyperoxicMask ? 2.4f : 0.0f);
            float pap = performedPapJumps ? 4.8f : 0.0f;
            float acidosisDelay = usedBicarbonateBuffer ? 12.5f : 0.0f;

            int count = (usedBicarbonateBuffer ? 1 : 0) + (usedHyperoxicMask ? 1 : 0) + (performedPapJumps ? 1 : 0);
            float readiness = Mathf.Clamp01(0.70f + (count * 0.10f));

            string summary = $"Priming Protocol: pH {ph:F2} | SpO2 {spo2:F1}% | PAP +{pap:F1}% | Acidosis Delay +{acidosisDelay:F1}%";

            return new PreRacePrimingProfile
            {
                bloodPhLevel = ph,
                arterialOxygenSatPct = spo2,
                neuromuscularPapBonusPct = pap,
                lateRaceAcidosisDelayPct = acidosisDelay,
                overallReadinessIndex01 = readiness,
                protocolSummary = summary
            };
        }
    }
}
