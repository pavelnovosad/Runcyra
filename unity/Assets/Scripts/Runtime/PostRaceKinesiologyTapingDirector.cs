using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Kinesiology Tape (K-Tape) Elastic Tension & Dermal Wave Director.
    /// Simulates athletic elastomeric kinesiology taping: 140% pre-stretch tensile recoil,
    /// subcutaneous skin-lifting micro-convolutions for enhanced lymphatic drainage, and painless medical solvent wipe removal.
    /// </summary>
    public class PostRaceKinesiologyTapingDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct KinesiologyTapeState
        {
            public float tapeElasticPreStretchPct;// 140.0%
            public float lymphaticDecompressionBonusPct;// +35.0%
            public bool isTapeActiveOnDermis;
            public bool isTapeRemovedPainlessly;
            public string kinesiologyTapeSummary;
        }

        /// <summary>
        /// Pure static calculation of kinesiology tape elastomeric recoil and decompression.
        /// </summary>
        public static KinesiologyTapeState EvaluateKinesiologyTape(
            float preStretchPct = 140.0f,
            bool removeTape = false)
        {
            if (removeTape)
            {
                return new KinesiologyTapeState
                {
                    tapeElasticPreStretchPct = 0.0f,
                    lymphaticDecompressionBonusPct = 0.0f,
                    isTapeActiveOnDermis = false,
                    isTapeRemovedPainlessly = true,
                    kinesiologyTapeSummary = "K-TAPE REMOVED: Dermal solvent applied & skin clean without irritation."
                };
            }

            float stretch = Mathf.Clamp(preStretchPct, 110.0f, 150.0f);
            float decompress = 20.0f + ((stretch - 110.0f) / 40.0f * 15.0f); // Up to +35%

            string summary = $"KINESIOLOGY TAPE (K-Tape): {stretch:F0}% Pre-Stretch Recoil | Lymphatic Drainage: +{decompress:F0}% [DERMAL CONVOLUTION ACTIVE]";

            return new KinesiologyTapeState
            {
                tapeElasticPreStretchPct = stretch,
                lymphaticDecompressionBonusPct = decompress,
                isTapeActiveOnDermis = true,
                isTapeRemovedPainlessly = false,
                kinesiologyTapeSummary = summary
            };
        }
    }
}
