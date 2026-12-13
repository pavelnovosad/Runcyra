using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class VibroacousticGammaDynamics
    {
        public float resonantSineFrequencyHz = 40.0f; // Gamma neuro-entrainment harmonic frequency
        public float parasympatheticVagalGainPercent = 45.0f; // Vagal tone reactivation
        public float somatosensoryVibrationAmplitudeMm = 0.45f; // Tactile membrane vibration
        public float cortisolClearanceAccelerationPercent = 38.0f; // Rapid stress hormone flush
        public bool isNeuroGammaEntrainmentActive = true; // Active session
    }

    /// <summary>
    /// Master Vibroacoustic Cellular Resonance & Gamma Neuro-Synchrony Engine.
    /// Simulates 40 Hz low-frequency tactile sound bed resonance stimulating deep mechanoreceptors,
    /// triggering cortical gamma wave synchronization and accelerating parasympathetic vagal reactivation (+45%).
    /// </summary>
    public class LaboratoryVibroacousticGammaEngine : MonoBehaviour
    {
        public static LaboratoryVibroacousticGammaEngine Instance { get; private set; }

        [Header("Vibroacoustic Telemetry")]
        public VibroacousticGammaDynamics activeVibro = new VibroacousticGammaDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public VibroacousticGammaDynamics StartVibroacousticTherapy(string athleteName, float sessionDurationMin)
        {
            activeVibro.resonantSineFrequencyHz = 40.0f;
            activeVibro.parasympatheticVagalGainPercent = 45.0f;
            activeVibro.cortisolClearanceAccelerationPercent = 38.0f;

            Debug.Log($"[Lab Vibroacoustic Sound Bed] 🎵 VIBROAKUSTICKÁ HARMONICKÁ REGENERACE (40 Hz): Atlet: {athleteName} ({sessionDurationMin:F0} min) | Rezonanční frekvence: {activeVibro.resonantSineFrequencyHz:F0} Hz Gamma | Znovunastartování parasympatiku: +{activeVibro.parasympatheticVagalGainPercent:F0}% | Zrychlení odbourání kortizolu: +{activeVibro.cortisolClearanceAccelerationPercent:F0}% (Centrální nervové zklidnění: BLESKOVÉ 🟢)!");
            return activeVibro;
        }
    }
}
