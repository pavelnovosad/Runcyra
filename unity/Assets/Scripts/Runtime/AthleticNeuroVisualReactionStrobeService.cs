using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Neuro-Visual Reaction Stroboscopic Occlusion Eyewear Service.
    /// Manages clinical neuro-visual training using liquid-crystal stroboscopic occlusion eyewear (variable 1 Hz - 20 Hz flicker rates):
    /// Enhances dynamic visual acuity (+40%), sharpens hurdle approach depth perception, and reduces motor reaction latency (-30ms).
    /// </summary>
    public class AthleticNeuroVisualReactionStrobeService : MonoBehaviour
    {
        [System.Serializable]
        public struct NeuroStrobeState
        {
            public float stroboscopicFlickerRateHz;// e.g. 6.0 Hz
            public float dynamicVisualAcuityBoostPct;// +40.0%
            public float reactionLatencyReductionMs;// -30.0 ms
            public bool isStrobeTrainingActive;
            public string strobeClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of neuro-visual strobe training.
        /// </summary>
        public static NeuroStrobeState EvaluateStrobeDrill(
            int sessionDurationMinutes,
            float flickerFrequencyHz = 6.0f)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 10, 30);
            float acuity = 20.0f + ((mins / 30.0f) * 20.0f);  // Up to +40%
            float latency = 15.0f + ((mins / 30.0f) * 15.0f); // Up to -30 ms

            string report = $"NEURO-STROBE DRILL ({flickerFrequencyHz:F1} Hz Occlusion): {mins} Mins | Visual Acuity: +{acuity:F0}% | Reaction Latency: -{latency:F0}ms";

            return new NeuroStrobeState
            {
                stroboscopicFlickerRateHz = flickerFrequencyHz,
                dynamicVisualAcuityBoostPct = acuity,
                reactionLatencyReductionMs = latency,
                isStrobeTrainingActive = true,
                strobeClinicalReport = report
            };
        }
    }
}
