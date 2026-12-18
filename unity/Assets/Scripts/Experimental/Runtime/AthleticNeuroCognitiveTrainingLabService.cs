using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Neuro-Cognitive EEG Reaction & Visual Strobe Lab Service.
    /// Manages the team's cognitive neuroscience performance lab: High-frequency visual strobe eyewear training,
    /// EEG brainwave neurofeedback, -15ms auditory reaction speed reduction, and +45% focus stability under stadium crowd roar.
    /// </summary>
    public class AthleticNeuroCognitiveTrainingLabService : MonoBehaviour
    {
        [System.Serializable]
        public struct NeuroLabState
        {
            public string labFacilityName;       // "Cyra Athletic Neuro-Cognitive Institute"
            public int neuroTrainingLevel;       // Tier 1 to 5
            public float reactionTimeImprovementMs;// -5ms to -15ms
            public float cognitiveFocusStabilityPct;// +45.0%
            public bool isEegBiofeedbackActive;
            public string neuroTrainingSummary;
        }

        /// <summary>
        /// Pure static calculation of neuro-cognitive training and reaction speed gains.
        /// </summary>
        public static NeuroLabState EvaluateNeuroLab(
            int facilityTier)
        {
            int tier = Mathf.Clamp(facilityTier, 1, 5);
            float msGain = 5.0f + (tier * 2.0f); // Up to 15ms reduction
            float focus = 20.0f + (tier * 5.0f); // Up to +45%

            string summary = $"NEURO LAB [Tier {tier}]: Visual Strobe Training | Reaction Speed Gain: -{msGain:F0}ms | Focus Stability: +{focus:F0}%";

            return new NeuroLabState
            {
                labFacilityName = "Cyra Athletic Neuro-Cognitive Performance Lab",
                neuroTrainingLevel = tier,
                reactionTimeImprovementMs = msGain,
                cognitiveFocusStabilityPct = focus,
                isEegBiofeedbackActive = true,
                neuroTrainingSummary = summary
            };
        }
    }
}
