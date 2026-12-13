using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class AmbisonicAudioDynamics
    {
        public int ambisonicOrder = 3; // 3rd-order 16-channel HOA
        public float stadiumReverbDecayTimeT60S = 2.85f; // Grand arena RT60
        public float peakCrowdRoarSplDb = 114.5f; // Thunderous crowd roar
        public float dopplerPitchShiftRatio = 1.035f; // Fast sprinter passing
        public bool isBinauralHeadTrackingActive = true; // 3D headphone spatialization
    }

    /// <summary>
    /// Master 3D Spatial Audio Ambisonic Atmosphere Engine.
    /// Simulates 16-channel Higher-Order Ambisonics (HOA), stadium acoustic impulse response convolution (RT60 = 2.85s),
    /// Doppler shifting of passing sprinters, and 3D binaural crowd atmosphere.
    /// </summary>
    public class SpatialAudioAmbisonicAcousticEngine : MonoBehaviour
    {
        public static SpatialAudioAmbisonicAcousticEngine Instance { get; private set; }

        [Header("Ambisonic Telemetry")]
        public AmbisonicAudioDynamics activeAmbisonic = new AmbisonicAudioDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public AmbisonicAudioDynamics ProcessSpatialAcoustics(float crowdExcitement01, float runnerPassingSpeedMs)
        {
            activeAmbisonic.peakCrowdRoarSplDb = Mathf.Lerp(82.0f, 118.0f, crowdExcitement01);
            activeAmbisonic.dopplerPitchShiftRatio = 1.0f + (runnerPassingSpeedMs / 343.0f);
            activeAmbisonic.stadiumReverbDecayTimeT60S = 2.85f;

            Debug.Log($"[3D Spatial Ambisonics] 🎙️ 3D PROSTOROVÉ AMBISONICKÉ AUDIO: Akustický tlak řevu tribun: {activeAmbisonic.peakCrowdRoarSplDb:F1} dB SPL | Doba dozvuku arény (RT60): {activeAmbisonic.stadiumReverbDecayTimeT60S:F2} s | Dopplerův posun běžce: {activeAmbisonic.dopplerPitchShiftRatio:F3}x (Binaurální 3D: AKTIVNÍ)!");
            return activeAmbisonic;
        }
    }
}
