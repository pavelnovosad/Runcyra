using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic 40 Hz Gamma-Wave Neuro-Entrainment & Pre-Race Focus Service.
    /// Manages the team's clinical 40 Hz gamma photic-stroboscopic stimulation & binaural brainwave entrainment:
    /// Motor cortex neural firing synchronization, +35% reaction focus sharpness, and -55% pre-competition cortisol anxiety reduction.
    /// </summary>
    public class AthleticGammaWaveNeuroSyncService : MonoBehaviour
    {
        [System.Serializable]
        public struct GammaNeuroSyncState
        {
            public float entrainmentFrequencyHz; // 40.0 Hz (Gamma)
            public float preRaceFocusSharpnessBoostPct;// +35.0%
            public float preRaceAnxietyReductionPct;   // -55.0%
            public bool isGammaEntrainmentCompleted;
            public string gammaClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of gamma-wave neuro-entrainment.
        /// </summary>
        public static GammaNeuroSyncState EvaluateGammaSession(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 10, 25);
            float focus = 20.0f + ((mins / 25.0f) * 15.0f);   // Up to +35%
            float anxiety = 30.0f + ((mins / 25.0f) * 25.0f); // Up to -55%

            string report = $"GAMMA NEURO-SYNC (40 Hz Photic/Binaural): {mins} Mins | Focus Sharpness: +{focus:F0}% | Pre-Race Anxiety: -{anxiety:F0}%";

            return new GammaNeuroSyncState
            {
                entrainmentFrequencyHz = 40.0f,
                preRaceFocusSharpnessBoostPct = focus,
                preRaceAnxietyReductionPct = anxiety,
                isGammaEntrainmentCompleted = true,
                gammaClinicalReport = report
            };
        }
    }
}
