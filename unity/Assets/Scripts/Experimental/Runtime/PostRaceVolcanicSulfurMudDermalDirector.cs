using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Icelandic Volcanic Sulfur Thermal Mud Wrap Director.
    /// Simulates deep thermal mineral recovery using Icelandic geothermal volcanic sulfur clay:
    /// Transdermal detoxification (+65%), anti-inflammatory tendon sheath soothing (-50% chronic soreness), and matte obsidian skin finish.
    /// </summary>
    public class PostRaceVolcanicSulfurMudDermalDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct VolcanicMudState
        {
            public float transdermalDetoxBoostPct;// +65.0%
            public float tendonSorenessReductionPct;// -50.0%
            public float matteObsidianTexture01;  // 0.92
            public bool isSulfurMudWrapActive;
            public string volcanicMudClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of volcanic sulfur mud wrap.
        /// </summary>
        public static VolcanicMudState EvaluateSulfurMudWrap(
            int wrapDurationMinutes)
        {
            int mins = Mathf.Clamp(wrapDurationMinutes, 15, 45);
            float detox = 35.0f + ((mins / 45.0f) * 30.0f);   // Up to +65%
            float soreness = 25.0f + ((mins / 45.0f) * 25.0f);// Up to -50%
            float texture = 0.65f + ((mins / 45.0f) * 0.27f); // Up to 0.92

            string summary = $"VOLCANIC SULFUR MUD WRAP: {mins} Mins | Detox: +{detox:F0}% | Tendon Soreness: -{soreness:F0}% | Obsidian Finish: {texture * 100:F0}%";

            return new VolcanicMudState
            {
                transdermalDetoxBoostPct = detox,
                tendonSorenessReductionPct = soreness,
                matteObsidianTexture01 = texture,
                isSulfurMudWrapActive = true,
                volcanicMudClinicalSummary = summary
            };
        }
    }
}
