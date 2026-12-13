using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Vault Pine Resin Tacky Adhesive & Citrus Solvent Wipe Director.
    /// Simulates authentic pole vault grip adhesion: High-viscosity pine rosin (colophony) and Venice turpentine
    /// coating on palms and pole grip tape, tactile tackiness friction coefficient, and citrus terpene solvent cleansing.
    /// </summary>
    public class PostVaultPineResinAdhesiveDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct PineResinAdhesiveState
        {
            public float palmResinTackiness01;   // 0.0 to 0.95
            public float gripFrictionCoefficient;// 0.85 to 2.40
            public bool isCitrusSolventCleansed;
            public string resinAdhesiveSummary;
        }

        /// <summary>
        /// Pure static calculation of pine resin grip tackiness and citrus cleansing.
        /// </summary>
        public static PineResinAdhesiveState EvaluateResinAdhesion(
            float resinApplicationAmount01,
            bool applyCitrusSolventWipe = false)
        {
            if (applyCitrusSolventWipe)
            {
                return new PineResinAdhesiveState
                {
                    palmResinTackiness01 = 0.0f,
                    gripFrictionCoefficient = 0.85f,
                    isCitrusSolventCleansed = true,
                    resinAdhesiveSummary = "CITRUS SOLVENT CLEANSE: Pine resin dissolved & palms restored."
                };
            }

            float tackiness = Mathf.Clamp01(resinApplicationAmount01 * 0.95f);
            float friction = 1.0f + (tackiness * 1.40f); // Up to 2.40

            string summary = $"PINE RESIN (Colophony): Tackiness {tackiness * 100:F0}% | Friction Coeff: {friction:F2} [ZERO POLE SLIP]";

            return new PineResinAdhesiveState
            {
                palmResinTackiness01 = tackiness,
                gripFrictionCoefficient = friction,
                isCitrusSolventCleansed = false,
                resinAdhesiveSummary = summary
            };
        }
    }
}
