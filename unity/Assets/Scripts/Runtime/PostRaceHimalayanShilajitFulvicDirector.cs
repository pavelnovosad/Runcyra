using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Himalayan Shilajit Resin & Ionic Fulvic Acid Dermal Director.
    /// Simulates ancient high-altitude biological remineralization using pure wild Himalayan shilajit resin and ionic fulvic acid electrolytes:
    /// Delivers 84+ trace minerals transdermally (+80% remineralization), neutralizes cellular metabolic toxins (-60%), and leaves a warm golden amber satin sheen.
    /// </summary>
    public class PostRaceHimalayanShilajitFulvicDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ShilajitFulvicState
        {
            public float transdermalRemineralizationPct;// +80.0%
            public float cellularDetoxificationBoostPct;// +60.0%
            public float goldenAmberSatinFinish01;      // 0.98
            public bool isShilajitTreatmentActive;
            public string shilajitClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Himalayan shilajit and fulvic acid therapy.
        /// </summary>
        public static ShilajitFulvicState EvaluateShilajitTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float minerals = 45.0f + ((mins / 30.0f) * 35.0f); // Up to +80%
            float detox = 30.0f + ((mins / 30.0f) * 30.0f);    // Up to +60%
            float amber = 0.75f + ((mins / 30.0f) * 0.23f);    // Up to 0.98

            string summary = $"HIMALAYAN SHILAJIT & FULVIC WRAP: {mins} Mins | 84+ Trace Minerals: +{minerals:F0}% | Cellular Detox: +{detox:F0}% | Amber Sheen: {amber * 100:F0}%";

            return new ShilajitFulvicState
            {
                transdermalRemineralizationPct = minerals,
                cellularDetoxificationBoostPct = detox,
                goldenAmberSatinFinish01 = amber,
                isShilajitTreatmentActive = true,
                shilajitClinicalSummary = summary
            };
        }
    }
}
