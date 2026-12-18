using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Facial Marine Collagen & Hyaluronic Hydrogel Mask Director.
    /// Simulates celebrity athlete post-race dermal recovery: Pure marine bio-collagen and multi-molecular
    /// hyaluronic acid hydrogel sheet mask application, -60% trans-epidermal water loss (TEWL), and radiant glass-skin specular glow.
    /// </summary>
    public class PostRaceFacialCollagenHydrogelDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct FacialCollagenMaskState
        {
            public float facialHydrationBoostPct;// +65.0%
            public float transepidermalWaterLossReductionPct;// -60.0%
            public float glassSkinSpecularSheen01;// 0.0 to 0.85
            public bool isMaskApplied;
            public string collagenMaskSummary;
        }

        /// <summary>
        /// Pure static calculation of facial collagen mask rehydration and radiance.
        /// </summary>
        public static FacialCollagenMaskState EvaluateFacialMask(
            int maskApplicationMinutes,
            bool isMaskApplied = true)
        {
            if (!isMaskApplied)
            {
                return new FacialCollagenMaskState
                {
                    facialHydrationBoostPct = 0.0f,
                    transepidermalWaterLossReductionPct = 0.0f,
                    glassSkinSpecularSheen01 = 0.10f,
                    isMaskApplied = false,
                    collagenMaskSummary = "MASK REMOVED: Dermal essence fully absorbed & skin protected."
                };
            }

            int mins = Mathf.Clamp(maskApplicationMinutes, 10, 30);
            float hydration = 35.0f + ((mins / 30.0f) * 30.0f); // Up to +65%
            float tewl = 30.0f + ((mins / 30.0f) * 30.0f);      // Up to -60%
            float sheen = 0.40f + ((mins / 30.0f) * 0.45f);    // Up to 0.85

            string summary = $"COLLAGEN HYDROGEL MASK: {mins} Mins | Hydration: +{hydration:F0}% | TEWL Loss: -{tewl:F0}% | Glass-Skin Glow: {sheen * 100:F0}%";

            return new FacialCollagenMaskState
            {
                facialHydrationBoostPct = hydration,
                transepidermalWaterLossReductionPct = tewl,
                glassSkinSpecularSheen01 = sheen,
                isMaskApplied = true,
                collagenMaskSummary = summary
            };
        }
    }
}
