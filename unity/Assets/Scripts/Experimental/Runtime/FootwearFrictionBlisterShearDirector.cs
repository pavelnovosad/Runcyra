using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Footwear Friction Blister & Dermal Shear Stress Director.
    /// Simulates high repetitive in-shoe shear forces (>180 N) in ultra-stiff carbon sprint spikes:
    /// Epidermal layer separation, intra-epidermal serous fluid blister bubble development (0.0 to 1.0),
    /// and trackside medical anti-friction silicone patch relief.
    /// </summary>
    public class FootwearFrictionBlisterShearDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct FrictionBlisterState
        {
            public float inShoeShearForceNewtons;  // 80 to 240 N
            public float blisterFluidBubbleVolume01;// 0.0 to 0.85 (Bubble fullness)
            public float dermalPainPenaltyPct;     // 0% to 6.5%
            public bool isAntiFrictionPatchApplied;
            public string podiatryMedicalSummary;
        }

        /// <summary>
        /// Pure static calculation of in-spike friction blister development.
        /// </summary>
        public static FrictionBlisterState CalculateBlisterStress(
            float totalRaceDistanceMeters,
            float spikeFitTightness01 = 0.85f,
            bool hasAntiFrictionPatch = false)
        {
            if (hasAntiFrictionPatch)
            {
                return new FrictionBlisterState
                {
                    inShoeShearForceNewtons = 45.0f,
                    blisterFluidBubbleVolume01 = 0.0f,
                    dermalPainPenaltyPct = 0.0f,
                    isAntiFrictionPatchApplied = true,
                    podiatryMedicalSummary = "SILICONE HEEL PATCH ACTIVE: 100% Blister Friction Shielded."
                };
            }

            // High shear occurs at sprint speeds with stiff carbon plates
            float shearN = 120f + (spikeFitTightness01 * 85f);

            // Blister develops over distance (> 800m or multiple sprint rounds)
            float blisterProgress = Mathf.Clamp01((totalRaceDistanceMeters - 400f) / 2000f) * spikeFitTightness01;
            float pain = blisterProgress * 6.5f;

            string report = blisterProgress > 0.1f
                ? $"DERMAL BLISTER: {blisterProgress * 100:F0}% Fluid Fullness | Shear Force: {shearN:F0} N | Stride Pain Penalty: -{pain:F1}%"
                : "HEALTHY HEEL DERMIS: Normal frictional shear tolerance.";

            return new FrictionBlisterState
            {
                inShoeShearForceNewtons = shearN,
                blisterFluidBubbleVolume01 = blisterProgress,
                dermalPainPenaltyPct = pain,
                isAntiFrictionPatchApplied = false,
                podiatryMedicalSummary = report
            };
        }
    }
}
