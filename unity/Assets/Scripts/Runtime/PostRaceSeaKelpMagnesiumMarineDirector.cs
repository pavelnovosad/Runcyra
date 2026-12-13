using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Oceanic Sea Kelp & Marine Magnesium Dermal Remineralization Director.
    /// Simulates deep-sea marine recovery: Wild harvested sea kelp (Laminaria digitata) bio-wrap,
    /// concentrated ocean magnesium ion infusion (+60% cellular remineralization), osmotic fluid drainage, and oceanic glass skin sheen.
    /// </summary>
    public class PostRaceSeaKelpMagnesiumMarineDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SeaKelpMarineState
        {
            public float cellularRemineralizationPct;// +60.0%
            public float osmoticDrainageBoostPct;   // +55.0%
            public float oceanicGlassSheen01;       // 0.92
            public bool isMarineKelpWrapActive;
            public string marineKelpClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of marine sea kelp and magnesium wrap efficacy.
        /// </summary>
        public static SeaKelpMarineState EvaluateMarineKelpWrap(
            int wrapDurationMinutes)
        {
            int mins = Mathf.Clamp(wrapDurationMinutes, 10, 30);
            float mineral = 30.0f + ((mins / 30.0f) * 30.0f); // Up to +60%
            float drainage = 25.0f + ((mins / 30.0f) * 30.0f);// Up to +55%
            float sheen = 0.60f + ((mins / 30.0f) * 0.32f);   // Up to 0.92

            string summary = $"SEA KELP & MARINE MG WRAP: {mins} Mins | Minerals: +{mineral:F0}% | Drainage: +{drainage:F0}% | Ocean Sheen: {sheen * 100:F0}%";

            return new SeaKelpMarineState
            {
                cellularRemineralizationPct = mineral,
                osmoticDrainageBoostPct = drainage,
                oceanicGlassSheen01 = sheen,
                isMarineKelpWrapActive = true,
                marineKelpClinicalSummary = summary
            };
        }
    }
}
