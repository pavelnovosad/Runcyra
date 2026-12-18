using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Volumetric Spectator Crowd Ocean, Mexican Wave & Camera Flashbulbs.
    /// Simulates 80,000-seat stadium crowd dynamics: Mexican Wave (La Ola) propagation,
    /// randomized camera flashbulb sparkles in upper grandstands, national flag fabric flutter,
    /// and stadium acoustics volume scaling (up to 118 dB).
    /// </summary>
    public class StadiumSpectatorVolumetricCrowdOcean : MonoBehaviour
    {
        [System.Serializable]
        public struct CrowdWaveState
        {
            public float waveCurrentAngleDeg;    // 0 to 360 degrees around track
            public float spectatorJumpHeightM;   // Wave vertical displacement
            public int activeFlashbulbCount;     // Sparkling sparkles in tier per frame
            public float crowdRoarDecibels;      // 70 dB (quiet) to 118 dB (roaring)
            public float flagWavingFrequencyHz;  // Wind flutter rate
            public string crowdStatusSummary;
        }

        /// <summary>
        /// Pure static calculation of stadium crowd dynamics given time and event excitement.
        /// </summary>
        public static CrowdWaveState CalculateCrowdState(
            float timeSec,
            float stadiumExcitement01,
            int stadiumCapacity = 80000,
            bool isGunshotOrFinish = false)
        {
            // Mexican wave completes a full circle every 18 seconds (20 deg/sec)
            float waveAngle = (timeSec * 20f) % 360f;

            // Wave height jumps higher with excitement
            float jumpHeight = 0.40f + (stadiumExcitement01 * 0.45f);

            // Flashbulbs: explosion of flashes at start gun / WR finish (up to 150 flashes/frame)
            int flashes = isGunshotOrFinish
                ? Mathf.RoundToInt(60 + (stadiumExcitement01 * 90f))
                : Mathf.RoundToInt(5 + (stadiumExcitement01 * 25f));

            // Sound volume: base 75 dB + up to 43 dB based on excitement and crowd size
            float crowdFactor = Mathf.Clamp01(stadiumCapacity / 80000f);
            float db = 75f + (stadiumExcitement01 * 40f * crowdFactor);
            if (isGunshotOrFinish) db = Mathf.Min(118f, db + 4f);

            float flagHz = 1.2f + (stadiumExcitement01 * 1.5f);

            return new CrowdWaveState
            {
                waveCurrentAngleDeg = waveAngle,
                spectatorJumpHeightM = jumpHeight,
                activeFlashbulbCount = flashes,
                crowdRoarDecibels = db,
                flagWavingFrequencyHz = flagHz,
                crowdStatusSummary = $"Crowd ({stadiumCapacity:N0} seats): {db:F1} dB | Wave Angle: {waveAngle:F0}° | Flashes: {flashes}"
            };
        }
    }
}
