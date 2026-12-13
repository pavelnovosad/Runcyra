using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Dermal Friction Chafing & Anti-Chafing Barrier Director.
    /// Simulates authentic high-friction athletic dermis dynamics: Fabric-to-skin friction micro-abrasion along
    /// inner thighs, underarms, and clavicle straps, preventive hydrophobic silicone balm barriers, and hydrocolloid soothing patches.
    /// </summary>
    public class PostRaceChafingBarrierDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ChafingBarrierState
        {
            public float dermalFrictionErythema01;// 0.0 to 0.75
            public bool isSiliconeBarrierApplied;
            public bool isHydrocolloidPatchApplied;
            public string chafingProtectionSummary;
        }

        /// <summary>
        /// Pure static calculation of skin chafing friction and preventive barrier protection.
        /// </summary>
        public static ChafingBarrierState EvaluateChafingProtection(
            float raceDistanceKm,
            bool applySiliconeBarrier = true,
            bool applyPostRacePatch = false)
        {
            if (applySiliconeBarrier)
            {
                return new ChafingBarrierState
                {
                    dermalFrictionErythema01 = 0.05f,
                    isSiliconeBarrierApplied = true,
                    isHydrocolloidPatchApplied = applyPostRacePatch,
                    chafingProtectionSummary = "SILICONE BARRIER ACTIVE: 0% Friction chafing across thighs & shoulders."
                };
            }

            float redness = Mathf.Clamp01((raceDistanceKm / 42.195f) * 0.75f);
            string summary = applyPostRacePatch
                ? "HYDROCOLLOID PATCH APPLIED: Chafed skin protected & cooling relief active."
                : $"CHAFING ERYTHEMA: {redness * 100:F0}% Skin Redness [UNPROTECTED FRICTION]";

            return new ChafingBarrierState
            {
                dermalFrictionErythema01 = redness,
                isSiliconeBarrierApplied = false,
                isHydrocolloidPatchApplied = applyPostRacePatch,
                chafingProtectionSummary = summary
            };
        }
    }
}
