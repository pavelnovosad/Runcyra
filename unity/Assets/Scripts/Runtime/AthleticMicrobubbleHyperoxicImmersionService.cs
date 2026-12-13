using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Hyperoxic Oxygen Microbubble (50-Micron) Hydrotherapy Service.
    /// Manages clinical hyperbaric aquatic recovery utilizing 50-micron oxygen-supersaturated microbubbles (150 kPa dissolved O2):
    /// Enhances transdermal systemic oxygen saturation (+35%), flushes interstitial metabolic waste, and eliminates muscle stiffness (-70%).
    /// </summary>
    public class AthleticMicrobubbleHyperoxicImmersionService : MonoBehaviour
    {
        [System.Serializable]
        public struct HyperoxicBathState
        {
            public float microbubbleDiameterMicrons;// 50.0 um
            public float transdermalOxygenBoostPct; // +35.0%
            public float muscleStiffnessReductionPct;// -70.0%
            public bool isHyperoxicBathActive;
            public string hyperoxicBathReport;
        }

        /// <summary>
        /// Pure static calculation of hyperoxic microbubble hydrotherapy.
        /// </summary>
        public static HyperoxicBathState EvaluateMicrobubbleBath(
            int bathDurationMinutes)
        {
            int mins = Mathf.Clamp(bathDurationMinutes, 10, 30);
            float o2 = 20.0f + ((mins / 30.0f) * 15.0f);      // Up to +35%
            float stiffness = 40.0f + ((mins / 30.0f) * 30.0f);// Up to -70%

            string report = $"HYPEROXIC MICROBUBBLE BATH (50um O2): {mins} Mins | O2 Saturation: +{o2:F0}% | Muscle Stiffness: -{stiffness:F0}%";

            return new HyperoxicBathState
            {
                microbubbleDiameterMicrons = 50.0f,
                transdermalOxygenBoostPct = o2,
                muscleStiffnessReductionPct = stiffness,
                isHyperoxicBathActive = true,
                hyperoxicBathReport = report
            };
        }
    }
}
