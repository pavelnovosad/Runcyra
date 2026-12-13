using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Micronized Zinc Oxide & Aloe Dermal Chafe Repair Director.
    /// Simulates distance runner chafing relief: Micronized pharmaceutical zinc oxide & organic aloe vera
    /// barrier ointment application across inner thighs and underarms, +65% lipid barrier restoration, and soothing mineral sheen.
    /// </summary>
    public class PostRaceZincOxideChafeRecoveryDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ZincChafeState
        {
            public float lipidBarrierRestorationPct;// +65.0%
            public float frictionErythemaReductionPct;// -60.0%
            public float zincProtectiveSheen01;    // 0.0 to 0.85
            public bool isZincBarrierActive;
            public string zincCareSummary;
        }

        /// <summary>
        /// Pure static calculation of zinc oxide barrier cream application.
        /// </summary>
        public static ZincChafeState EvaluateZincBalm(
            float zincBalmMassGrams,
            bool isBarrierApplied = true)
        {
            if (!isBarrierApplied || zincBalmMassGrams <= 0.0f)
            {
                return new ZincChafeState
                {
                    lipidBarrierRestorationPct = 0.0f,
                    frictionErythemaReductionPct = 0.0f,
                    zincProtectiveSheen01 = 0.0f,
                    isZincBarrierActive = false,
                    zincCareSummary = "NO BARRIER APPLIED: Dermal friction unresolved."
                };
            }

            float coverage = Mathf.Clamp01(zincBalmMassGrams / 25.0f);
            float barrier = coverage * 65.0f; // Up to +65%
            float erythema = coverage * 60.0f;// Up to -60%
            float sheen = coverage * 0.85f;

            string summary = $"ZINC OXIDE & ALOE BARRIER: {zincBalmMassGrams:F0}g Applied | Lipid Repair: +{barrier:F0}% | Erythema Relief: -{erythema:F0}% [MINERAL SHIELD ACTIVE]";

            return new ZincChafeState
            {
                lipidBarrierRestorationPct = barrier,
                frictionErythemaReductionPct = erythema,
                zincProtectiveSheen01 = sheen,
                isZincBarrierActive = true,
                zincCareSummary = summary
            };
        }
    }
}
