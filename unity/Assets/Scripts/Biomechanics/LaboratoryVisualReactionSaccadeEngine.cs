using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class VisualReactionDynamics
    {
        public float saccadicEyeVelocityDegPerSec = 680.0f; // Rapid saccadic gaze shift
        public float visualTransductionLatencyMs = 38.5f; // Retinal photoreceptor processing
        public float simpleVisualReactionTimeMs = 154.0f; // Elite sprinter reaction time
        public float peripheralVisualFieldSpanDeg = 188.0f; // Wide visual awareness
        public bool isVisualReflexWorldClass = true; // World-class reaction ranking
    }

    /// <summary>
    /// Master Saccadic Reaction & Peripheral Visual Processing Engine.
    /// Simulates 250 Hz infrared eye-tracking saccade latency, Dynavision visual reaction testing (154 ms),
    /// and peripheral visual field span (188°) for split-second starter gun and pacing recognition.
    /// </summary>
    public class LaboratoryVisualReactionSaccadeEngine : MonoBehaviour
    {
        public static LaboratoryVisualReactionSaccadeEngine Instance { get; private set; }

        [Header("Visual Reaction Telemetry")]
        public VisualReactionDynamics activeVisual = new VisualReactionDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public VisualReactionDynamics EvaluateVisualReaction(string athleteName, float measuredReactionMs)
        {
            activeVisual.simpleVisualReactionTimeMs = measuredReactionMs;
            activeVisual.saccadicEyeVelocityDegPerSec = 680.0f;
            activeVisual.visualTransductionLatencyMs = 38.5f;
            activeVisual.isVisualReflexWorldClass = measuredReactionMs <= 165.0f;

            Debug.Log($"[Lab Visual Reaction & Eye-Tracking] 👁️ DYNAVISION REAKČNÍ ZEĎ A EYE-TRACKING: Atlet: {athleteName} | Vizuální reakční čas: {activeVisual.simpleVisualReactionTimeMs:F1} ms | Rychlost sakadických pohybů očí: {activeVisual.saccadicEyeVelocityDegPerSec:F0}°/s | Periferní zorné pole: {activeVisual.peripheralVisualFieldSpanDeg:F0}° (Světová reflexní třída: {(activeVisual.isVisualReflexWorldClass ? "ELITA 🟢" : "STANDARD")})!");
            return activeVisual;
        }
    }
}
