using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class EmgTelemetryDynamics
    {
        public int activeSensorCount = 16; // 16 wireless Delsys Trigno channels
        public float samplingFrequencyHz = 4000.0f; // High-frequency 4kHz ADC
        public float peakRmsMicrovolts = 845.0f; // Root-mean-square amplitude
        public float medianFrequencyHz = 118.0f; // Neuromuscular spectral frequency
        public float motorUnitFiringRatePps = 48.0f; // Pulses per second
        public bool isLocalizedFatigueDetected = false; // Fatigue spectral shift
    }

    /// <summary>
    /// Master High-Density 16-Channel Wireless sEMG Muscle Activation Engine.
    /// Simulates 4,000 Hz electromyography action potentials, RMS motor unit recruitment,
    /// firing synchrony in biceps femoris / vastus lateralis / gastrocnemius, and spectral fatigue shift.
    /// </summary>
    public class LaboratoryHighDensityEmgEngine : MonoBehaviour
    {
        public static LaboratoryHighDensityEmgEngine Instance { get; private set; }

        [Header("sEMG Telemetry")]
        public EmgTelemetryDynamics activeEmg = new EmgTelemetryDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public EmgTelemetryDynamics MeasureMuscleActivation(string muscleGroup, float exertionPercent)
        {
            activeEmg.peakRmsMicrovolts = Mathf.Lerp(120.0f, 950.0f, exertionPercent);
            activeEmg.motorUnitFiringRatePps = Mathf.Lerp(15.0f, 52.0f, exertionPercent);
            activeEmg.medianFrequencyHz = Mathf.Lerp(125.0f, 92.0f, exertionPercent);
            activeEmg.isLocalizedFatigueDetected = activeEmg.medianFrequencyHz < 95.0f;

            Debug.Log($"[Lab Wireless sEMG Telemetry] ⚡ BEZDRÁTOVÉ 16KANÁLOVÉ EMG (4 kHz): Sval: {muscleGroup.ToUpper()} | Úsilí: {exertionPercent * 100f:F0}% | RMS amplituda: {activeEmg.peakRmsMicrovolts:F0} µV | Frekvence výbojů motorických jednotek: {activeEmg.motorUnitFiringRatePps:F0} Hz | Mediánová frekvence: {activeEmg.medianFrequencyHz:F1} Hz (Únava: {(activeEmg.isLocalizedFatigueDetected ? "DETEKOVÁNA" : "OPTIMÁLNÍ ČERSTVOST")})!");
            return activeEmg;
        }
    }
}
