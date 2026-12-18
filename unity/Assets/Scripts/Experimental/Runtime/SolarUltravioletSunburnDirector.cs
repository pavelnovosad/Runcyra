using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Solar Ultraviolet (UV) Sunburn & Dermal Erythema Director.
    /// Simulates high-UV daytime championship heats (Doha, Eugene, Tokyo):
    /// Fitzpatrick phototype melanin response (Types I to VI), erythema redness progression,
    /// and SPF 50+ broad-spectrum sunscreen dermal protection.
    /// </summary>
    public class SolarUltravioletSunburnDirector : MonoBehaviour
    {
        public enum FitzpatrickSkinType
        {
            TypeI_PaleWhite_AlwaysBurns,
            TypeII_FairWhite_UsuallyBurns,
            TypeIII_MediumWhite_SometimesBurns,
            TypeIV_Olive_RarelyBurns,
            TypeV_Brown_VeryRarelyBurns,
            TypeVI_DarkBrownBlack_NeverBurns
        }

        [System.Serializable]
        public struct SunburnErythemaState
        {
            public float ambientUvIndex;           // 1 to 12+ (Extreme)
            public FitzpatrickSkinType skinType;
            public bool isSpf50SunscreenApplied;
            public float dermalErythemaRedness01;  // 0.0 to 0.75
            public float cellularHeatStressPenaltyPct;// 0% to 8%
            public string ultravioletDiagnosticReport;
        }

        /// <summary>
        /// Pure static calculation of UV dermal erythema and sunscreen protection.
        /// </summary>
        public static SunburnErythemaState CalculateSunburnState(
            float uvIndex,
            FitzpatrickSkinType skin,
            float exposureDurationMinutes,
            bool hasAppliedSpf50)
        {
            if (hasAppliedSpf50)
            {
                return new SunburnErythemaState
                {
                    ambientUvIndex = uvIndex,
                    skinType = skin,
                    isSpf50SunscreenApplied = true,
                    dermalErythemaRedness01 = 0.0f,
                    cellularHeatStressPenaltyPct = 0.0f,
                    ultravioletDiagnosticReport = $"SPF 50+ SHIELD ACTIVE: 98% UV Blocked (Zero Dermal Erythema)"
                };
            }

            // Burn susceptibility factor by skin type (Type I burns 4x faster than Type V)
            float burnSusceptibility;
            switch (skin)
            {
                case FitzpatrickSkinType.TypeI_PaleWhite_AlwaysBurns:
                    burnSusceptibility = 1.0f;
                    break;
                case FitzpatrickSkinType.TypeII_FairWhite_UsuallyBurns:
                    burnSusceptibility = 0.75f;
                    break;
                case FitzpatrickSkinType.TypeIII_MediumWhite_SometimesBurns:
                    burnSusceptibility = 0.50f;
                    break;
                case FitzpatrickSkinType.TypeIV_Olive_RarelyBurns:
                    burnSusceptibility = 0.25f;
                    break;
                case FitzpatrickSkinType.TypeV_Brown_VeryRarelyBurns:
                    burnSusceptibility = 0.10f;
                    break;
                case FitzpatrickSkinType.TypeVI_DarkBrownBlack_NeverBurns:
                default:
                    burnSusceptibility = 0.02f;
                    break;
            }

            float uvDose = (uvIndex / 10f) * (exposureDurationMinutes / 60f) * burnSusceptibility;
            float redness = Mathf.Clamp01(uvDose * 0.8f);
            float penalty = redness * 6.5f;

            string report = $"SOLAR UV [{uvIndex:F0} Index]: {exposureDurationMinutes:F0} Mins Exposure ({skin}) | Sunburn Redness: {redness * 100:F0}% | Heat Stress: -{penalty:F1}%";

            return new SunburnErythemaState
            {
                ambientUvIndex = uvIndex,
                skinType = skin,
                isSpf50SunscreenApplied = false,
                dermalErythemaRedness01 = redness,
                cellularHeatStressPenaltyPct = penalty,
                ultravioletDiagnosticReport = report
            };
        }
    }
}
