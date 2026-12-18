using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Bib Number Adhesive Residue & Dermal Tension Director.
    /// Simulates post-race removal of paper/synthetic competition bib numbers on singlet & skin:
    /// Dermal adhesive glue residue, square cutaneous erythema (redness) from tape pull, and gentle micellar wipe cleansing.
    /// </summary>
    public class PostRaceBibNumberAdhesiveResidueDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct BibAdhesiveState
        {
            public float adhesiveResidueStickiness01; // 0.0 to 0.85
            public float dermalErythemaSquareRedness01;// 0.0 to 0.70
            public bool isCleansedWithWipe;
            public float skinDiscomfortLevel01;      // 0.0 to 0.40
            public string bibAdhesiveStatusReport;
        }

        /// <summary>
        /// Pure static calculation of bib adhesive residue and skin cleansing.
        /// </summary>
        public static BibAdhesiveState EvaluateBibRemoval(
            float raceSweatSaturation01,
            bool isCleansingWipeApplied = false)
        {
            if (isCleansingWipeApplied)
            {
                return new BibAdhesiveState
                {
                    adhesiveResidueStickiness01 = 0.0f,
                    dermalErythemaSquareRedness01 = 0.05f,
                    isCleansedWithWipe = true,
                    skinDiscomfortLevel01 = 0.0f,
                    bibAdhesiveStatusReport = "BIB NUMBER CLEANSING: Micellar wipe dissolved adhesive residue & calmed skin."
                };
            }

            float stickiness = Mathf.Clamp(0.85f - (raceSweatSaturation01 * 0.35f), 0.20f, 0.85f);
            float redness = 0.45f;
            float discomfort = stickiness * 0.35f;

            string report = $"BIB NUMBER REMOVED: Dermal glue stickiness {stickiness * 100:F0}% | Cutaneous redness: {redness * 100:F0}%.";

            return new BibAdhesiveState
            {
                adhesiveResidueStickiness01 = stickiness,
                dermalErythemaSquareRedness01 = redness,
                isCleansedWithWipe = false,
                skinDiscomfortLevel01 = discomfort,
                bibAdhesiveStatusReport = report
            };
        }
    }
}
