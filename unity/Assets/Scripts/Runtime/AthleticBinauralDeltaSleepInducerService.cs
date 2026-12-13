using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Binaural Delta Soundwave Sleep & Natural HGH Chamber Service.
    /// Manages the team's clinical neuro-acoustic sleep isolation chambers: 0.5Hz–4.0Hz delta binaural frequency entrainment,
    /// deep slow-wave sleep (SWS) extension, +40% natural Human Growth Hormone (HGH) pulse release, and central nervous system revitalization.
    /// </summary>
    public class AthleticBinauralDeltaSleepInducerService : MonoBehaviour
    {
        [System.Serializable]
        public struct BinauralDeltaSleepState
        {
            public float binauralEntrainmentFrequencyHz;// 2.5 Hz (Delta)
            public float slowWaveSleepExtensionPct;// +45.0%
            public float naturalHghPulseIncreasePct;// +40.0%
            public bool isSleepEntrainmentActive;
            public string neuroAcousticReport;
        }

        /// <summary>
        /// Pure static calculation of delta sleep soundwave entrainment and HGH release.
        /// </summary>
        public static BinauralDeltaSleepState EvaluateDeltaSleep(
            int sleepChamberHours)
        {
            int hours = Mathf.Clamp(sleepChamberHours, 4, 9);
            float sws = 20.0f + ((hours / 9.0f) * 25.0f); // Up to +45%
            float hgh = 18.0f + ((hours / 9.0f) * 22.0f); // Up to +40%

            string report = $"BINAURAL DELTA POD (2.5 Hz): {hours} Hours Deep Entrainment | SWS Sleep: +{sws:F0}% | Endogenous HGH: +{hgh:F0}%";

            return new BinauralDeltaSleepState
            {
                binauralEntrainmentFrequencyHz = 2.5f,
                slowWaveSleepExtensionPct = sws,
                naturalHghPulseIncreasePct = hgh,
                isSleepEntrainmentActive = true,
                neuroAcousticReport = report
            };
        }
    }
}
