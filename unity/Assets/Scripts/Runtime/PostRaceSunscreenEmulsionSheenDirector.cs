using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race SPF 50+ Sunscreen Sweat Emulsion & Iridescent Sheen Director.
    /// Simulates intense sunny session dermal physics: Hydrophobic mineral sunscreen (Zinc Oxide / Titanium Dioxide)
    /// mixing with high-output sweat glands, producing milky droplet emulsion beading, pearlescent iridescent specular sheen, and micellar cleansing.
    /// </summary>
    public class PostRaceSunscreenEmulsionSheenDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SunscreenEmulsionState
        {
            public float sunscreenSpfRating;     // e.g. 50.0
            public float emulsionMilkySheen01;   // 0.0 to 0.85
            public float pearlescentIridescence01;// 0.0 to 0.75
            public bool isMicellarCleansed;
            public string sunscreenDermalSummary;
        }

        /// <summary>
        /// Pure static calculation of sunscreen sweat emulsion and pearlescent sheen.
        /// </summary>
        public static SunscreenEmulsionState EvaluateSunscreenEmulsion(
            float sunUvIndex,
            float sweatRate01,
            bool isMicellarWiped = false)
        {
            if (isMicellarWiped)
            {
                return new SunscreenEmulsionState
                {
                    sunscreenSpfRating = 50.0f,
                    emulsionMilkySheen01 = 0.0f,
                    pearlescentIridescence01 = 0.0f,
                    isMicellarCleansed = true,
                    sunscreenDermalSummary = "MICELLAR CLEANSE: Sunscreen mineral emulsion removed & skin hydrated."
                };
            }

            float sheen = Mathf.Clamp01((sunUvIndex / 10.0f) * sweatRate01 * 0.90f);
            float iridescence = sheen * 0.82f;

            string summary = $"SUNSCREEN EMULSION (SPF 50+): {sheen * 100:F0}% Mineral Emulsion | Pearlescent Sheen: {iridescence * 100:F0}% [UV SHIELD ACTIVE]";

            return new SunscreenEmulsionState
            {
                sunscreenSpfRating = 50.0f,
                emulsionMilkySheen01 = sheen,
                pearlescentIridescence01 = iridescence,
                isMicellarCleansed = false,
                sunscreenDermalSummary = summary
            };
        }
    }
}
