using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Trackside Official Hardware & Ultrasonic Wind Gauge Orchestrator.
    /// Manages trackside broadcast devices: Digital Ultrasonic Wind Gauge Anemometers,
    /// Omega Start Information System (SIS) false-start block speakers,
    /// high-speed trackside rail camera dollies, and electronic optical theodolites.
    /// </summary>
    public class TracksideBroadcastEquipmentOrchestrator : MonoBehaviour
    {
        [System.Serializable]
        public struct AnemometerReading
        {
            public float windSpeedMps;           // e.g. +1.4 m/s
            public bool isLegalWorldRecord;      // <= +2.0 m/s
            public string digitalLedDisplayString;// "+1.4 m/s [LEGAL]"
            public Color ledDisplayColor;        // Green for legal, Red for wind-aided
        }

        [System.Serializable]
        public struct StartInformationSystemSensor
        {
            public int laneNumber;
            public float reactionTimeMs;         // Legal: >= 100ms
            public bool isFalseStart;            // < 100ms = False start disqualification
            public float blockPadPressureN;      // Peak force exerted on pad
            public string diagnosticStatus;
        }

        /// <summary>
        /// Evaluates official wind gauge reading according to World Athletics rules.
        /// </summary>
        public static AnemometerReading EvaluateWindGauge(float measuredWindMps)
        {
            // Round to 1 decimal place per WA standard
            float rounded = Mathf.Round(measuredWindMps * 10f) / 10f;
            bool isLegal = rounded <= 2.0f;

            string sign = rounded >= 0 ? "+" : "";
            string status = isLegal ? "LEGAL" : "WIND-AIDED";
            string display = $"{sign}{rounded:F1} m/s [{status}]";
            Color color = isLegal ? new Color(0.18f, 0.85f, 0.35f, 1.0f) : new Color(0.95f, 0.20f, 0.15f, 1.0f);

            return new AnemometerReading
            {
                windSpeedMps = rounded,
                isLegalWorldRecord = isLegal,
                digitalLedDisplayString = display,
                ledDisplayColor = color
            };
        }

        /// <summary>
        /// Evaluates block sensor for false start detection (< 100ms rule).
        /// </summary>
        public static StartInformationSystemSensor EvaluateBlockSensor(int lane, float reactionTimeMs, float athleteThrustN = 1200f)
        {
            bool falseStart = reactionTimeMs < 100.0f;
            string diag = falseStart
                ? $"LANE {lane} FALSE START! Reaction: {reactionTimeMs:F0}ms (< 100ms limit). Red card issued."
                : $"LANE {lane} CLEAN START. Reaction: {reactionTimeMs:F0}ms. Peak pressure: {athleteThrustN:F0}N.";

            return new StartInformationSystemSensor
            {
                laneNumber = lane,
                reactionTimeMs = reactionTimeMs,
                isFalseStart = falseStart,
                blockPadPressureN = athleteThrustN,
                diagnosticStatus = diag
            };
        }
    }
}
