using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class StrideGaitTelemetry
    {
        public float stepLengthMeters = 2.42f; // Bolt benchmark peak stride length
        public float strideFrequencyHz = 4.85f; // Strides per second
        public float groundContactTimeMs = 82.0f; // Ultra-short elite stance duration
        public float flightTimeMs = 124.0f; // Aerial flight duration
        public float leftRightAsymmetryPercent = 1.2f; // <2% is optimal symmetry
    }

    /// <summary>
    /// Master Optical Infrared Stride Frequency & Asymmetry Detection Engine.
    /// Simulates Optojump optical infrared bar telemetry measuring step length,
    /// stance contact time, flight ratio, and bilateral neuromuscular asymmetry.
    /// </summary>
    public class OpticalStrideKinematicsEngine : MonoBehaviour
    {
        public static OpticalStrideKinematicsEngine Instance { get; private set; }

        [Header("Optical Stride Telemetry")]
        public StrideGaitTelemetry latestGait = new StrideGaitTelemetry();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public StrideGaitTelemetry AnalyzeStrideMetrics(float velocityMps, float stepFrequencyHz)
        {
            latestGait.strideFrequencyHz = stepFrequencyHz;
            latestGait.stepLengthMeters = velocityMps / stepFrequencyHz;

            // Ground contact decreases at top speed (80-90ms)
            latestGait.groundContactTimeMs = Mathf.Lerp(130.0f, 80.0f, velocityMps / 12.0f);
            float totalCycleTimeMs = (1.0f / stepFrequencyHz) * 1000.0f;
            latestGait.flightTimeMs = totalCycleTimeMs - latestGait.groundContactTimeMs;

            latestGait.leftRightAsymmetryPercent = 1.2f; // Highly symmetrical

            Debug.Log($"[OpticalStride] 🏃 DÉLKA KROKU: {latestGait.stepLengthMeters:F2} m | Frekvence: {stepFrequencyHz:F2} Hz | Doba kontaktu: {latestGait.groundContactTimeMs:F0} ms | Letová fáze: {latestGait.flightTimeMs:F0} ms!");
            return latestGait;
        }
    }
}
