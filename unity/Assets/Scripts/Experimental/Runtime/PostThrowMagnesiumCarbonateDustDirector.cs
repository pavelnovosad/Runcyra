using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Throw Magnesium Carbonate (MgCO3) Chalk Dust & Cloud Director.
    /// Simulates authentic Olympic throwing chalk dynamics: Microscopic white powder particles clinging to
    /// fingers, palm, neck collarbone pocket, atmospheric chalk puff cloud on implement release, and dry towel blow-off.
    /// </summary>
    public class PostThrowMagnesiumCarbonateDustDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ChalkDustState
        {
            public float palmChalkDensity01;     // 0.0 to 0.95
            public float neckPocketChalkResidue01;// 0.0 to 0.85
            public float releasePuffCloudDensity01;// 0.0 to 0.90
            public bool isChalkWipedClean;
            public string chalkDepositionSummary;
        }

        /// <summary>
        /// Pure static calculation of throwing chalk dust adhesion and cloud dispersion.
        /// </summary>
        public static ChalkDustState EvaluateChalkDust(
            float chalkApplicationAmount01,
            bool isTowelWiped = false)
        {
            if (isTowelWiped)
            {
                return new ChalkDustState
                {
                    palmChalkDensity01 = 0.05f,
                    neckPocketChalkResidue01 = 0.0f,
                    releasePuffCloudDensity01 = 0.0f,
                    isChalkWipedClean = true,
                    chalkDepositionSummary = "TOWEL WIPE COMPLETED: Chalk dust removed from neck & hands."
                };
            }

            float palm = Mathf.Clamp01(chalkApplicationAmount01 * 0.95f);
            float neck = palm * 0.82f;
            float puff = palm * 0.88f;

            string summary = $"MAGNESIUM CHALK (MgCO3): Palm Grip {palm * 100:F0}% | Neck Pocket: {neck * 100:F0}% | Release Cloud: {puff * 100:F0}%";

            return new ChalkDustState
            {
                palmChalkDensity01 = palm,
                neckPocketChalkResidue01 = neck,
                releasePuffCloudDensity01 = puff,
                isChalkWipedClean = false,
                chalkDepositionSummary = summary
            };
        }
    }
}
