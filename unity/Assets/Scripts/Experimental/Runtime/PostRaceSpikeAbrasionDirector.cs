using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Spike Abrasion & Antiseptic Dermal Care Director.
    /// Simulates incidental pack contact abrasions from 6mm steel pyramid spikes in crowded middle-distance packs:
    /// Superficial cutaneous scratch marks along lower calves and shins, local erythema, and trackside antiseptic spray soothing.
    /// </summary>
    public class PostRaceSpikeAbrasionDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SpikeAbrasionState
        {
            public int spikePinScratchCount;     // 0 to 4 scratches
            public float abrasionSeverity01;     // 0.0 to 0.75
            public bool isAntisepticTreated;
            public float strideDiscomfortPenaltyPct;// 0.0% to 2.5%
            public string medicalTreatmentReport;
        }

        /// <summary>
        /// Pure static calculation of pack collision spike abrasions and medical treatment.
        /// </summary>
        public static SpikeAbrasionState EvaluateSpikeContact(
            int packDensityLevel,
            bool isAntisepticApplied = false)
        {
            if (isAntisepticApplied)
            {
                return new SpikeAbrasionState
                {
                    spikePinScratchCount = 1,
                    abrasionSeverity01 = 0.05f,
                    isAntisepticTreated = true,
                    strideDiscomfortPenaltyPct = 0.0f,
                    medicalTreatmentReport = "ANTISEPTIC SPRAY APPLIED: Shins disinfected & sealed with flexible skin barrier."
                };
            }

            int scratches = Mathf.Clamp(packDensityLevel - 1, 0, 3);
            float severity = scratches * 0.22f;
            float penalty = severity * 2.5f;

            string report = scratches > 0
                ? $"INCIDENTAL SPIKE SCRATCHES: {scratches} superficial pin scratches on shin dermis | Discomfort: -{penalty:F1}% Stride Cadence."
                : "CLEAN DERMIS: Zero spike contact in pack.";

            return new SpikeAbrasionState
            {
                spikePinScratchCount = scratches,
                abrasionSeverity01 = severity,
                isAntisepticTreated = false,
                strideDiscomfortPenaltyPct = penalty,
                medicalTreatmentReport = report
            };
        }
    }
}
