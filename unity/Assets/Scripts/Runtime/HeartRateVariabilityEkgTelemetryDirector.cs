using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Real-Time EKG Cardiac Waveform & Heart Rate Variability (HRV) Telemetry Director.
    /// Synthesizes physiological P-Q-R-S-T electrocardiogram vectors, parasympathetic vagal tone (RMSSD: 25ms to 95ms),
    /// and sympathetic nervous stress spikes during pre-race blocks silence.
    /// </summary>
    public class HeartRateVariabilityEkgTelemetryDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct EkgTelemetryState
        {
            public float currentHeartRateBpm;    // 48 BPM (resting) to 196 BPM (peak exertion)
            public float hrvRmssdMilliseconds;   // 25ms (max stress) to 85ms (calm recovery)
            public float ekgVoltageMilliVolts;   // -0.5mV to +2.4mV (R-wave spike)
            public float sympatheticToneRatio01; // 0.0 (deep calm) to 1.0 (fight-or-flight adrenaline)
            public string cardiacStateDiagnosis;
        }

        /// <summary>
        /// Pure static calculation of EKG waveform voltage and HRV autonomic tone.
        /// </summary>
        public static EkgTelemetryState EvaluateCardiacState(
            float currentBpm,
            float cycleTimeSeconds,
            bool isPreRaceGunSilence = false)
        {
            float bpm = Mathf.Clamp(currentBpm, 45f, 210f);
            float beatDurationSec = 60.0f / bpm;
            float tInBeat = cycleTimeSeconds % beatDurationSec;
            float phase01 = tInBeat / beatDurationSec;

            // R-peak occurs at phase ~ 0.15 with sharp +2.2mV deflection
            float voltage = 0.0f;
            if (phase01 >= 0.05f && phase01 < 0.12f)
            {
                // P-wave (atrial depolarization)
                voltage = 0.25f * Mathf.Sin((phase01 - 0.05f) / 0.07f * Mathf.PI);
            }
            else if (phase01 >= 0.13f && phase01 < 0.18f)
            {
                // QRS-complex (ventricular depolarization spike)
                voltage = 2.2f * Mathf.Sin((phase01 - 0.13f) / 0.05f * Mathf.PI);
            }
            else if (phase01 >= 0.25f && phase01 < 0.40f)
            {
                // T-wave (ventricular repolarization)
                voltage = 0.35f * Mathf.Sin((phase01 - 0.25f) / 0.15f * Mathf.PI);
            }

            // HRV RMSSD decreases at high heart rates and stress
            float hrv = isPreRaceGunSilence
                ? Mathf.Lerp(45f, 28f, (bpm - 100f) / 90f)
                : Mathf.Lerp(85f, 22f, (bpm - 60f) / 140f);
            hrv = Mathf.Clamp(hrv, 18f, 95f);

            float sympathetic = isPreRaceGunSilence ? 0.95f : Mathf.Clamp01((bpm - 70f) / 120f);

            string diag = isPreRaceGunSilence
                ? $"EKG PRE-RACE ADRENALINE: {bpm:F0} BPM | HRV RMSSD: {hrv:F1}ms (Sympathetic Surge {sympathetic * 100:F0}%)"
                : $"EKG CARDIAC TELEMETRY: {bpm:F0} BPM | Voltage: {voltage:+0.00;-0.00} mV | HRV: {hrv:F1}ms";

            return new EkgTelemetryState
            {
                currentHeartRateBpm = bpm,
                hrvRmssdMilliseconds = hrv,
                ekgVoltageMilliVolts = voltage,
                sympatheticToneRatio01 = sympathetic,
                cardiacStateDiagnosis = diag
            };
        }
    }
}
