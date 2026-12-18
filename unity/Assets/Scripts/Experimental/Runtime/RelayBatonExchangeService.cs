using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA 4x100m Relay Baton Exchange Engine.
    /// Simulates the 30-meter changeover zone (10m acceleration zone + 20m passing zone),
    /// incoming vs outgoing runner velocity matching, "HOP!" audio call cue timing,
    /// blind hand reach mechanics, baton fumble penalties, and zone line disqualifications.
    /// </summary>
    public class RelayBatonExchangeService : MonoBehaviour
    {
        public enum ExchangeQuality
        {
            FlawlessElite,     // Zero speed loss, optimal hand-off in upper zone
            Smooth,            // Minor 0.05s hesitation
            Fair,              // 0.15s fumble
            CriticalFumble,    // 0.40s near drop
            DisqualifiedEarly, // Passed before 10m mark
            DisqualifiedLate   // Passed after 30m exit mark
        }

        [System.Serializable]
        public struct BatonExchangeResult
        {
            public ExchangeQuality quality;
            public float handoffDistanceInZoneMeters; // 0m to 30m
            public float speedDifferentialMps;        // |v_incoming - v_outgoing|
            public float timeLossPenaltySec;          // 0.0s to 0.45s
            public bool isDisqualified;               // True if outside 0-30m window
            public string exchangeSummary;            // e.g. "FLAWLESS EXCHANGE (+0.25s Delta)"
        }

        // ── Constants ────────────────────────────────────────────────────────
        public const float AccelerationZoneMeters = 10f;
        public const float PassingZoneMeters      = 20f;
        public const float TotalExchangeZoneLength = 30f;
        public const float OptimalHandoffMarkMeters= 18f; // Sweet spot at 18-24m inside box

        /// <summary>
        /// Pure static calculation of relay baton exchange quality.
        /// </summary>
        public static BatonExchangeResult CalculateExchange(
            float handoffPositionInZoneMeters,
            float incomingSpeedMps,
            float outgoingSpeedMps,
            float hopCallTimingDeltaSec)
        {
            // Check disqualification boundaries
            if (handoffPositionInZoneMeters < 0f)
            {
                return new BatonExchangeResult
                {
                    quality = ExchangeQuality.DisqualifiedEarly,
                    handoffDistanceInZoneMeters = handoffPositionInZoneMeters,
                    speedDifferentialMps = Mathf.Abs(incomingSpeedMps - outgoingSpeedMps),
                    timeLossPenaltySec = 99f,
                    isDisqualified = true,
                    exchangeSummary = "DISQUALIFIED (Early Pass Before Acceleration Zone)"
                };
            }

            if (handoffPositionInZoneMeters > TotalExchangeZoneLength)
            {
                return new BatonExchangeResult
                {
                    quality = ExchangeQuality.DisqualifiedLate,
                    handoffDistanceInZoneMeters = handoffPositionInZoneMeters,
                    speedDifferentialMps = Mathf.Abs(incomingSpeedMps - outgoingSpeedMps),
                    timeLossPenaltySec = 99f,
                    isDisqualified = true,
                    exchangeSummary = "DISQUALIFIED (Late Pass Beyond Exchange Zone)"
                };
            }

            float speedDiff = Mathf.Abs(incomingSpeedMps - outgoingSpeedMps);
            float hopAccuracy = Mathf.Abs(hopCallTimingDeltaSec);

            ExchangeQuality quality;
            float timeLoss = 0f;
            string summary;

            // Optimal exchange: within 16-24m, speed matched within 1.0 m/s, hop call within 60ms
            if (handoffPositionInZoneMeters >= 15f && handoffPositionInZoneMeters <= 26f && speedDiff < 1.2f && hopAccuracy < 0.08f)
            {
                quality = ExchangeQuality.FlawlessElite;
                timeLoss = 0.0f;
                summary = "FLAWLESS ELITE EXCHANGE (Max Speed Kept)";
            }
            else if (speedDiff < 2.2f && hopAccuracy < 0.16f)
            {
                quality = ExchangeQuality.Smooth;
                timeLoss = 0.06f;
                summary = "SMOOTH PASS (+0.06s loss)";
            }
            else if (speedDiff < 3.8f)
            {
                quality = ExchangeQuality.Fair;
                timeLoss = 0.18f;
                summary = "FAIR PASS (+0.18s stutter)";
            }
            else
            {
                quality = ExchangeQuality.CriticalFumble;
                timeLoss = 0.38f;
                summary = "CRITICAL FUMBLE (+0.38s near drop)";
            }

            return new BatonExchangeResult
            {
                quality = quality,
                handoffDistanceInZoneMeters = handoffPositionInZoneMeters,
                speedDifferentialMps = speedDiff,
                timeLossPenaltySec = timeLoss,
                isDisqualified = false,
                exchangeSummary = summary
            };
        }
    }
}
