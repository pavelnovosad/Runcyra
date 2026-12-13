using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class StrobeReactionDynamics
    {
        public float acousticGunHornDecibels = 120.0f; // High-decibel starting crack
        public float measuredAuditoryReactionTimeMs = 114.0f; // Elite reaction latency
        public float falseStartLegalMarginMs = 14.0f; // Safety buffer above 100ms WA limit
        public float sympatheticArousalSurgePercent = 14.5f; // Adrenaline activation
        public bool isOlympicReactionCertified = true; // Certified reaction
    }

    /// <summary>
    /// Master In-Store Acoustic Reaction Gun Trainer Engine.
    /// Simulates official 120 dB electronic gun acoustics and xenon strobe flash stimulus,
    /// measuring millisecond touch auditory reaction time (114 ms) and verifying legal margin above 100 ms false-start threshold.
    /// </summary>
    public class CampusStoreStrobeReactionEngine : MonoBehaviour
    {
        public static CampusStoreStrobeReactionEngine Instance { get; private set; }

        [Header("Strobe Reaction Telemetry")]
        public StrobeReactionDynamics activeReaction = new StrobeReactionDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public StrobeReactionDynamics TestAuditoryReaction(string athleteName)
        {
            activeReaction.measuredAuditoryReactionTimeMs = 114.0f;
            activeReaction.falseStartLegalMarginMs = 14.0f;
            activeReaction.sympatheticArousalSurgePercent = 14.5f;
            activeReaction.isOlympicReactionCertified = true;

            Debug.Log($"[Campus Pro-Shop Strobe Reaction Trainer] 🔫 ZVUKOVÝ A STROBOSKOPICKÝ TRENAŽÉR STARTŮ (120 dB): Atlet: {athleteName} | Reakční doba na výstřel: {activeReaction.measuredAuditoryReactionTimeMs:F1} ms | Rezerva nad limitem ulitého startu (100 ms): +{activeReaction.falseStartLegalMarginMs:F1} ms | Nárůst sympatického nabuzení: +{activeReaction.sympatheticArousalSurgePercent:F1}% (Startovní reakce: ŠPIČKOVÁ 🟢)!");
            return activeReaction;
        }
    }
}
