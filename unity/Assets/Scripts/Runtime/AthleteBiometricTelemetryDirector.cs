using System;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

namespace RunCyra.Athletes
{
    /// <summary>
    /// Master Athlete Biometric & Physical Telemetry Director.
    /// Drives live ECG heart-rate pulse monitoring (140 -> 195 bpm),
    /// lactic acid blood concentration (mmol/L), and exertion strain gauges.
    /// </summary>
    public class AthleteBiometricTelemetryDirector : MonoBehaviour
    {
        [Header("Telemetry Labels")]
        public TMP_Text heartRateBpmText;
        public TMP_Text lactateConcentrationText;
        public Image ecgPulseWaveform;
        public Slider anaerobicFatigueSlider;

        private float _currentBpm = 145f;
        private float _currentLactate = 2.1f;

        public void UpdateBiometrics(float raceProgress01, float currentSpeedMps)
        {
            // Heart rate rises during all-out sprint effort
            _currentBpm = Mathf.Lerp(148f, 194f, raceProgress01);
            _currentLactate = Mathf.Lerp(2.1f, 16.8f, raceProgress01);

            if (heartRateBpmText != null)
            {
                heartRateBpmText.text = $"HR: {(int)_currentBpm} BPM";
                heartRateBpmText.color = _currentBpm > 185f ? new Color(1f, 0.2f, 0.2f) : Color.white;
            }

            if (lactateConcentrationText != null)
            {
                lactateConcentrationText.text = $"LACTATE: {_currentLactate:F1} mmol/L";
            }

            if (anaerobicFatigueSlider != null)
            {
                anaerobicFatigueSlider.value = raceProgress01;
            }
        }
    }
}
