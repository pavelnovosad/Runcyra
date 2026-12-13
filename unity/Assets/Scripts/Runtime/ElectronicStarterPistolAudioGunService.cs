using System;
using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// AAA World Athletics Electronic Silent Starter Pistol & Lane Speaker Audio Service.
    /// Simulates modern Olympic silent electronic guns: High-intensity visual strobe flash,
    /// simultaneous 0.000 ms block speaker audio transducer signals across all 8 lanes, and false-start recall beeps.
    /// </summary>
    public class ElectronicStarterPistolAudioGunService : MonoBehaviour
    {
        [System.Serializable]
        public struct ElectronicGunFireState
        {
            public bool isGunFired;
            public float strobeFlashIntensityLumens; // 15,000 Lumens optical flash
            public float laneAudioDelayMilliseconds; // 0.000 ms (identical for all lanes)
            public float traditionalAcousticDelaySavedMs;// Up to 32.0 ms saved for Lane 8
            public bool isFalseStartRecallActive;
            public string gunAudioTelemetryReport;
        }

        /// <summary>
        /// Pure static calculation of electronic gun firing and acoustic equality across lanes.
        /// </summary>
        public static ElectronicGunFireState TriggerGunFire(
            int athleteLaneNumber,
            bool isFalseStartRecall = false)
        {
            // In traditional gunpowder pistols, sound travels at 343 m/s (~3.6ms per lane distance)
            float traditionalDelay = (athleteLaneNumber - 1) * 3.65f;

            string report = isFalseStartRecall
                ? "RECALL BEEP (FALSE START): 800 Hz Dual Acoustic Pulse Transmitted to All Blocks!"
                : $"ELECTRONIC GUN FIRED: 15,000 Lumen Strobe | Lane {athleteLaneNumber} Speaker: 0.000 ms Delay (Saved {traditionalDelay:F1}ms acoustic lag)";

            return new ElectronicGunFireState
            {
                isGunFired = !isFalseStartRecall,
                strobeFlashIntensityLumens = isFalseStartRecall ? 0f : 15000f,
                laneAudioDelayMilliseconds = 0.0f,
                traditionalAcousticDelaySavedMs = traditionalDelay,
                isFalseStartRecallActive = isFalseStartRecall,
                gunAudioTelemetryReport = report
            };
        }
    }
}
