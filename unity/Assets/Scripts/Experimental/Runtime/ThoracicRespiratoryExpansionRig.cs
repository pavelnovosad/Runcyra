using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Thoracic Respiratory Ribcage Expansion & Breathing Cycle Rig.
    /// Simulates biomechanical ribcage volume expansion, clavicle rise/fall,
    /// respiratory frequency (12 to 64 breaths/min), and post-sprint recovery hyperventilation gasping.
    /// </summary>
    public class ThoracicRespiratoryExpansionRig : MonoBehaviour
    {
        [System.Serializable]
        public struct RibcageBreathingState
        {
            public float breathsPerMinute;       // 14 bpm (rest) to 60+ bpm (sprint)
            public float chestExpansionScale01;  // 0.0 to 1.0 (ribcage bone scale modifier)
            public float clavicleVerticalRiseMm; // 0.0mm to 14.5mm shoulder elevation
            public float tidalVolumeLiters;      // 0.5L (rest) to 3.6L (hyperventilation)
            public string respiratoryPhaseLabel; // "Inspiration", "Expiration", "Gasp"
        }

        /// <summary>
        /// Pure static calculation of thoracic ribcage expansion and clavicle movement.
        /// </summary>
        public static RibcageBreathingState CalculateBreathingCycle(
            float exertionLevel01,
            float timeSec,
            bool isPostRaceRecovery = false)
        {
            // Respiratory rate scales from 14 to 62 bpm based on exertion
            float bpm = Mathf.Lerp(14f, isPostRaceRecovery ? 58f : 44f, exertionLevel01);
            float cycleDurationSec = 60f / bpm;
            float phase = (timeSec % cycleDurationSec) / cycleDurationSec;

            // Inspiration is 40% of cycle, expiration is 60%
            float expansion01;
            string phaseName;

            if (phase < 0.40f)
            {
                // Inhalation expansion
                expansion01 = Mathf.Sin((phase / 0.40f) * (Mathf.PI / 2f));
                phaseName = "Inspiration";
            }
            else
            {
                // Exhalation deflation
                expansion01 = Mathf.Cos(((phase - 0.40f) / 0.60f) * (Mathf.PI / 2f));
                phaseName = isPostRaceRecovery ? "Recovery Gasp" : "Expiration";
            }

            float tidalVol = Mathf.Lerp(0.5f, 3.6f, exertionLevel01);
            float clavicleRise = expansion01 * Mathf.Lerp(2.0f, 14.0f, exertionLevel01);

            return new RibcageBreathingState
            {
                breathsPerMinute = bpm,
                chestExpansionScale01 = expansion01 * Mathf.Lerp(0.3f, 1.0f, exertionLevel01),
                clavicleVerticalRiseMm = clavicleRise,
                tidalVolumeLiters = tidalVol,
                respiratoryPhaseLabel = $"{phaseName} (BPM: {bpm:F0} | Tidal: {tidalVol:F1}L)"
            };
        }
    }
}
