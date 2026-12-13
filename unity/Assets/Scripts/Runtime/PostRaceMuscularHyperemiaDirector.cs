using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Muscular Reactive Hyperemia & Vascular Pump Director.
    /// Simulates acute post-sprint reactive arterial hyperemia:
    /// +12.5% cross-sectional myofibrillar muscle girth expansion from pooled microvascular blood flow,
    /// deep capillary erythema cutaneous redness, and gradual cool-down normalization.
    /// </summary>
    public class PostRaceMuscularHyperemiaDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ReactiveHyperemiaState
        {
            public float muscleGirthExpansionPct;// +0.0% to +12.8% (The Muscle Pump)
            public float capillaryMicrovascularFlush01;// 0.0 to 0.85
            public bool isPeakMusclePumpActive;
            public float coolDownDissipationMinutes;// 0 to 15 mins
            public string hyperemiaClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of reactive muscular hyperemia and muscle pump volume.
        /// </summary>
        public static ReactiveHyperemiaState EvaluateMusclePump(
            float raceAnaerobicIntensity01,
            bool isCoolDownJogCompleted = false)
        {
            if (isCoolDownJogCompleted)
            {
                return new ReactiveHyperemiaState
                {
                    muscleGirthExpansionPct = 2.0f,
                    capillaryMicrovascularFlush01 = 0.10f,
                    isPeakMusclePumpActive = false,
                    coolDownDissipationMinutes = 0.0f,
                    hyperemiaClinicalReport = "COOL-DOWN JOG COMPLETED: Venous blood pooled in muscles cleared via muscle pump action."
                };
            }

            float expansion = Mathf.Clamp(raceAnaerobicIntensity01 * 12.8f, 1.5f, 12.8f);
            float flush = expansion / 15.0f;
            bool peak = expansion >= 8.0f;

            string report = peak
                ? $"PEAK REACTIVE HYPEREMIA: +{expansion:F1}% Muscle Girth Expansion | Capillary Blood Flush: {flush * 100:F0}% [Extreme Muscle Pump]"
                : $"MILD HYPEREMIA: +{expansion:F1}% Muscle Girth.";

            return new ReactiveHyperemiaState
            {
                muscleGirthExpansionPct = expansion,
                capillaryMicrovascularFlush01 = flush,
                isPeakMusclePumpActive = peak,
                coolDownDissipationMinutes = 15.0f,
                hyperemiaClinicalReport = report
            };
        }
    }
}
