using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Vibroacoustic 40 Hz Spinal Decompression Bed Service.
    /// Manages the team's clinical vibroacoustic sound-wave therapy bed (40 Hz gamma sinusoidal vibrations + 25 kg axial spinal decompression):
    /// Intervertebral disc rehydration (+50%), -70% lumbar facet joint shear stress reduction, and profound neuromuscular relaxation.
    /// </summary>
    public class AthleticVibroacousticSpinalDecompressionService : MonoBehaviour
    {
        [System.Serializable]
        public struct SpinalDecompressionState
        {
            public float acousticFrequencyHz;    // 40.0 Hz
            public float axialTractionTensionKg; // 25.0 kg
            public float discRehydrationBoostPct;// +50.0%
            public float lumbarStressReductionPct;// -70.0%
            public bool isSpinalDecompressionActive;
            public string spinalTherapyReport;
        }

        /// <summary>
        /// Pure static calculation of vibroacoustic spinal decompression therapy.
        /// </summary>
        public static SpinalDecompressionState EvaluateSpinalTherapy(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 15, 45);
            float rehydration = 25.0f + ((mins / 45.0f) * 25.0f); // Up to +50%
            float stress = 40.0f + ((mins / 45.0f) * 30.0f);      // Up to -70%

            string report = $"VIBROACOUSTIC SPINAL BED (40 Hz • 25kg Traction): {mins} Mins | Disc Hydration: +{rehydration:F0}% | Lumbar Shear: -{stress:F0}%";

            return new SpinalDecompressionState
            {
                acousticFrequencyHz = 40.0f,
                axialTractionTensionKg = 25.0f,
                discRehydrationBoostPct = rehydration,
                lumbarStressReductionPct = stress,
                isSpinalDecompressionActive = true,
                spinalTherapyReport = report
            };
        }
    }
}
