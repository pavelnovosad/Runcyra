using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Pre-Race Muscular Striation & Sub-6% Bodyfat Definition Director.
    /// Simulates single-digit body fat (4.5% to 6.0%) elite sprint conditioning:
    /// High-definition inter-muscular fascia grooves along quadriceps, deltoids, and abdominal wall,
    /// dynamic normal-map micro-indentations, and specular glancing highlights under 4-point stadium floodlights.
    /// </summary>
    public class PreRaceMuscularStriationDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct MuscularStriationState
        {
            public float bodyFatPercentage;      // 4.5% to 14.0%
            public float striationDepthMm;       // 0.2 to 2.4 mm
            public float specularHighlightMultiplier;// 1.0 to 1.8x
            public bool isPeakShreddedDefinition;
            public string physiqueConditionSummary;
        }

        /// <summary>
        /// Pure static calculation of muscular striation and normal-map groove depth.
        /// </summary>
        public static MuscularStriationState EvaluatePhysiqueStriations(
            float bodyFatPct = 5.2f)
        {
            float clampedBf = Mathf.Clamp(bodyFatPct, 4.0f, 15.0f);
            bool isShredded = clampedBf <= 6.5f;

            float depth = isShredded ? Mathf.Lerp(2.4f, 0.6f, (clampedBf - 4.0f) / 2.5f) : 0.2f;
            float specular = isShredded ? Mathf.Lerp(1.85f, 1.25f, (clampedBf - 4.0f) / 2.5f) : 1.0f;

            string summary = isShredded
                ? $"PEAK CONDITIONING ({clampedBf:F1}% Bodyfat): Deep Fascia Striations ({depth:F1}mm depth) | Specular x{specular:F2}"
                : $"STANDARD CONDITIONING ({clampedBf:F1}% Bodyfat): Normal muscle bulk contour.";

            return new MuscularStriationState
            {
                bodyFatPercentage = clampedBf,
                striationDepthMm = depth,
                specularHighlightMultiplier = specular,
                isPeakShreddedDefinition = isShredded,
                physiqueConditionSummary = summary
            };
        }
    }
}
