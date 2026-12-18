using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Périgord Black Truffle SOD & Marine Caviar Phospholipids Dermal Director.
    /// Simulates ultra-luxurious post-race cellular recovery combining wild French Périgord black truffle SOD enzymes and Beluga caviar marine phospholipids:
    /// Restores the stratum corneum lipid bilayer (+85%), defends cellular membrane proteins against oxidative carbonylation (-65%), and imparts an obsidian caviar satin luster.
    /// </summary>
    public class PostRaceBlackTruffleCaviarDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct BlackTruffleCaviarState
        {
            public float lipidBilayerRestorationBoostPct;// +85.0%
            public float proteinCarbonylationDefensePct; // +65.0%
            public float obsidianCaviarSatinLuster01;    // 0.98
            public bool isTruffleCaviarActive;
            public string truffleCaviarClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Black Truffle and Caviar dermal treatment.
        /// </summary>
        public static BlackTruffleCaviarState EvaluateTruffleTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float lipid = 50.0f + ((mins / 30.0f) * 35.0f);  // Up to +85%
            float carb = 35.0f + ((mins / 30.0f) * 30.0f);   // Up to +65%
            float luster = 0.75f + ((mins / 30.0f) * 0.23f); // Up to 0.98

            string summary = $"PÉRIGORD TRUFFLE & CAVIAR WRAP: {mins} Mins | Lipid Bilayer: +{lipid:F0}% | Carbonylation Defense: +{carb:F0}% | Obsidian Sheen: {luster * 100:F0}%";

            return new BlackTruffleCaviarState
            {
                lipidBilayerRestorationBoostPct = lipid,
                proteinCarbonylationDefensePct = carb,
                obsidianCaviarSatinLuster01 = luster,
                isTruffleCaviarActive = true,
                truffleCaviarClinicalSummary = summary
            };
        }
    }
}
