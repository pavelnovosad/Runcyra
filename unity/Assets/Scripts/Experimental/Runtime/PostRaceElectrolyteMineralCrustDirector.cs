using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Dermal Electrolyte Mineral Crust & Crystalline Glint Director.
    /// Simulates evaporative hyper-concentrated sweat salt deposits (NaCl, K+, Mg2+) on the face and singlet:
    /// Crystalline white crust patterns along forehead, cheekbones, dynamic micro-glint specular reflections, and damp towel wipe relief.
    /// </summary>
    public class PostRaceElectrolyteMineralCrustDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct MineralSaltCrustState
        {
            public float sweatSodiumConcentrationMmolL;// 40 to 95 mmol/L
            public float mineralCrustOpacity01;        // 0.0 to 0.88
            public float crystallineSpecularGlint01;   // 0.0 to 0.95
            public bool isTowelWipedClean;
            public string mineralDepositionReport;
        }

        /// <summary>
        /// Pure static calculation of electrolyte mineral crust formation and glint.
        /// </summary>
        public static MineralSaltCrustState EvaluateMineralCrust(
            float totalSweatLossLiters,
            float sweatSodiumLevelMmolL = 72.0f,
            bool isTowelWiped = false)
        {
            if (isTowelWiped)
            {
                return new MineralSaltCrustState
                {
                    sweatSodiumConcentrationMmolL = sweatSodiumLevelMmolL,
                    mineralCrustOpacity01 = 0.0f,
                    crystallineSpecularGlint01 = 0.0f,
                    isTowelWipedClean = true,
                    mineralDepositionReport = "TOWEL WIPE COMPLETED: Skin cleared of mineral salt crust."
                };
            }

            float crust = Mathf.Clamp01((totalSweatLossLiters - 0.8f) / 1.5f) * (sweatSodiumLevelMmolL / 90.0f);
            float glint = crust * 0.92f;

            string report = crust > 0.15f
                ? $"MINERAL SALT CRUST: {crust * 100:F0}% Crystalline Density ({sweatSodiumLevelMmolL:F0} mmol/L NaCl) | Specular Sparkle: {glint * 100:F0}%"
                : "MINIMAL SALT RESIDUE: Standard sweat hydration balance.";

            return new MineralSaltCrustState
            {
                sweatSodiumConcentrationMmolL = sweatSodiumLevelMmolL,
                mineralCrustOpacity01 = crust,
                crystallineSpecularGlint01 = glint,
                isTowelWipedClean = false,
                mineralDepositionReport = report
            };
        }
    }
}
