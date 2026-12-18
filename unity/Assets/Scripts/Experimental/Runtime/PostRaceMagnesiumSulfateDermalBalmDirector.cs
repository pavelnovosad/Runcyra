using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Transdermal Magnesium Sulfate (MgSO4) Dermal Balm Director.
    /// Simulates post-endurance muscular restoration: Transdermal pharmaceutical-grade Epsom magnesium sulfate
    /// crystal emulsion rub, neuromuscular twitch inhibition, -60% DOMS soreness reduction, and glistening crystalline micro-sheen.
    /// </summary>
    public class PostRaceMagnesiumSulfateDermalBalmDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct MagnesiumBalmState
        {
            public float transdermalAbsorptionRatePct;// +75.0%
            public float neuromuscularTwitchReductionPct;// -65.0%
            public float domsSorenessReliefPct;      // +60.0%
            public bool isMagnesiumBalmApplied;
            public string magnesiumCareSummary;
        }

        /// <summary>
        /// Pure static calculation of transdermal magnesium balm efficacy.
        /// </summary>
        public static MagnesiumBalmState EvaluateMagnesiumBalm(
            float balmMassGrams,
            bool isMassageCompleted = true)
        {
            float coverage = Mathf.Clamp01(balmMassGrams / 40.0f);
            float twitch = coverage * 65.0f; // Up to -65%
            float doms = coverage * 60.0f;   // Up to +60%
            float absorption = coverage * 75.0f;

            string summary = $"MAGNESIUM SULFATE BALM: {balmMassGrams:F0}g Transdermal Rub | Twitch Relief: -{twitch:F0}% | DOMS Protection: +{doms:F0}% [CRYSTALLINE SHEEN ACTIVE]";

            return new MagnesiumBalmState
            {
                transdermalAbsorptionRatePct = absorption,
                neuromuscularTwitchReductionPct = twitch,
                domsSorenessReliefPct = doms,
                isMagnesiumBalmApplied = isMassageCompleted && balmMassGrams > 0.0f,
                magnesiumCareSummary = summary
            };
        }
    }
}
