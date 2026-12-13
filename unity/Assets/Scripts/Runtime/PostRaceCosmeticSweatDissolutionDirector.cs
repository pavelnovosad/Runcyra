using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Cosmetic Sweat Dissolution & Glitter Channeling Director.
    /// Simulates elite athletic cosmetics (eyeliner, lip sheen, holographic body glitter) interacting with high-exertion sweat:
    /// Sweat droplet bead channeling across cheekbones, micro-glitter dispersion, and post-race micellar foam cleansing.
    /// </summary>
    public class PostRaceCosmeticSweatDissolutionDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct CosmeticSweatState
        {
            public float cosmeticDissolution01;   // 0.0 to 0.75
            public float glitterDispersionSpread01;// 0.0 to 0.90
            public bool isCosmeticCleansed;
            public float cosmeticSponsorAppealBonusPct;// +25.0%
            public string cosmeticAestheticReport;
        }

        /// <summary>
        /// Pure static calculation of cosmetic sweat interaction and sponsor appeal.
        /// </summary>
        public static CosmeticSweatState EvaluateCosmeticSweat(
            float exertionSweatRate01,
            bool isCleansingFoamApplied = false)
        {
            if (isCleansingFoamApplied)
            {
                return new CosmeticSweatState
                {
                    cosmeticDissolution01 = 0.0f,
                    glitterDispersionSpread01 = 0.0f,
                    isCosmeticCleansed = true,
                    cosmeticSponsorAppealBonusPct = 25.0f,
                    cosmeticAestheticReport = "COSMETIC CLEANSING COMPLETED: Skin refreshed with active hydration toner."
                };
            }

            float dissolution = Mathf.Clamp01(exertionSweatRate01 * 0.72f);
            float glitter = Mathf.Clamp01(exertionSweatRate01 * 0.88f);

            string report = $"ATHLETIC GLITTER & MAKEUP: {dissolution * 100:F0}% Sweat-Channeling | {glitter * 100:F0}% Holographic Sparkle Spread (+25% Beauty Brand Appeal)";

            return new CosmeticSweatState
            {
                cosmeticDissolution01 = dissolution,
                glitterDispersionSpread01 = glitter,
                isCosmeticCleansed = false,
                cosmeticSponsorAppealBonusPct = 25.0f,
                cosmeticAestheticReport = report
            };
        }
    }
}
