using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// Offline progression (time-away) system.
    ///
    /// When the player returns after being offline, their athlete
    /// has been training and the world has advanced.
    ///
    /// What happens offline (per hour):
    ///   Training stat gain : 0.2% per hour (capped at 8h/day)
    ///   Fatigue recovery   : 5% per hour of rest
    ///   Injury recovery    : advances at 0.04 weeks per hour (≈ 1 day per 24h)
    ///   Fans gained        : 0–5 per hour (based on prestige × social activity)
    ///   Sponsor coins      : contract rate ÷ 168 per hour
    ///
    /// Daily event simulation:
    ///   Each 24h that passes, a lightweight simulation runs:
    ///     – Training session with random outcome (based on current stats)
    ///     – Rival athletes advance (so leaderboard stays dynamic)
    ///     – Weather for next meet is determined
    ///
    /// Caps:
    ///   Max offline claim: 72 hours (3 days)
    ///   Beyond that: world advances but no additional stat gain (prevents abuse)
    ///
    /// Shows a "Welcome Back" summary screen with all gains.
    /// </summary>
    public static class OfflineProgressionService
    {
        public struct OfflineResult
        {
            public TimeSpan elapsed;
            public float    statGainPercent;    // 0-1
            public float    fatigueRecovered;   // 0-1 points
            public float    injuryProgress;     // weeks recovered
            public int      fansGained;
            public int      coinsGained;
            public string   welcomeMessage;
            public bool     hasSignificantGain; // show welcome screen?
        }

        private const double MaxClaimHours   = 72.0;
        private const float  StatGainPerHour = 0.002f;   // 0.2% per hour
        private const float  FatiguePerHour  = 0.05f;    // 5% fatigue per hour
        private const float  InjuryPerHour   = 0.04f / 24f; // 0.04 weeks per hour (1 week per 25 days)
        private const float  MaxDailyStatHours = 8f;     // stat gain capped at 8h/day effective

        /// <summary>
        /// Call on app startup with the timestamp of last session close.
        /// Returns the accumulated gains to apply to WorldGameState.
        /// </summary>
        public static OfflineResult Calculate(DateTime lastClose, DateTime now,
                                              float currentFatigue, bool isInjured,
                                              int prestige, int activeContract)
        {
            TimeSpan elapsed     = now - lastClose;
            double   rawHours    = elapsed.TotalHours;
            double   claimedH    = Math.Min(rawHours, MaxClaimHours);

            // Stat gain: capped at MaxDailyStatHours per day.
            // e.g. 48h offline → 2 days × 8h = 16 effective hours (not 48).
            double days           = claimedH / 24.0;
            double effectiveHours = days * MaxDailyStatHours;
            float  statGain       = (float)effectiveHours * StatGainPerHour;
            statGain             = Mathf.Clamp01(statGain);

            // Fatigue recovery
            float fatigueRec     = Mathf.Clamp01((float)claimedH * FatiguePerHour);
            fatigueRec           = Mathf.Min(fatigueRec, currentFatigue); // can't over-recover

            // Injury recovery
            float injuryProgress = isInjured ? (float)claimedH * InjuryPerHour : 0f;

            // Fan growth (prestige-driven, diminishing)
            float fansPerHour    = Mathf.Clamp(prestige * 0.05f, 0f, 5f);
            int   fansGained     = Mathf.RoundToInt((float)claimedH * fansPerHour);

            // Contract coins: weekly contract rate ÷ 168 hours
            int coinsPerHour     = activeContract / 168;
            int coinsGained      = Mathf.RoundToInt((float)claimedH * coinsPerHour);

            bool significant     = claimedH >= 1.0 || fansGained > 0;

            return new OfflineResult
            {
                elapsed           = elapsed,
                statGainPercent   = statGain,
                fatigueRecovered  = fatigueRec,
                injuryProgress    = injuryProgress,
                fansGained        = fansGained,
                coinsGained       = coinsGained,
                hasSignificantGain= significant,
                welcomeMessage    = BuildWelcomeMessage(claimedH, statGain, fatigueRec,
                                                        fansGained, coinsGained, rawHours),
            };
        }

        private static string BuildWelcomeMessage(double hours, float statGain, float fatigueRec,
                                                   int fans, int coins, double rawHours)
        {
            string timeStr = hours >= 24 ? $"{(int)(hours/24)}d {(int)(hours%24)}h"
                           : $"{(int)hours}h {(int)((hours%1)*60)}m";

            string headline = hours >= 48 ? "Welcome back, champion! The world waited."
                            : hours >= 12 ? "You're back! Your training continued."
                            : "Good to see you again!";

            string gains = "";
            if (statGain > 0.01f) gains += $"\n  +{statGain*100:0.1}% training progress";
            if (fatigueRec > 0.05f) gains += $"\n  -{fatigueRec*100:0.0}% fatigue (rest)";
            if (fans > 0)    gains += $"\n  +{fans:N0} new fans";
            if (coins > 0)   gains += $"\n  +{coins:N0} sponsor coins";

            if (rawHours > MaxClaimHours)
                gains += $"\n  (Gains capped at {MaxClaimHours:0}h — world has moved on)";

            return $"{headline}\n\nAway for {timeStr}:{gains}";
        }

        /// <summary>Returns timestamp string formatted for "last seen" display.</summary>
        public static string FormatElapsed(DateTime lastClose)
        {
            var elapsed = DateTime.UtcNow - lastClose;
            if (elapsed.TotalMinutes < 1)  return "just now";
            if (elapsed.TotalMinutes < 60) return $"{(int)elapsed.TotalMinutes}m ago";
            if (elapsed.TotalHours   < 24) return $"{(int)elapsed.TotalHours}h ago";
            return $"{(int)elapsed.TotalDays}d ago";
        }

        /// <summary>
        /// Simulates one rival athlete advancing by approximately 'hours' of training.
        /// For field events (Long Jump / Triple Jump), higher distance = better, so improvement is added.
        /// For track events, lower time = better, so improvement is subtracted.
        /// </summary>
        public static float SimulateRivalProgress(float currentPB, float hours, System.Random rng,
            bool isFieldEvent = false)
        {
            float improvement = (float)(hours * 0.0001 * rng.NextDouble());
            // Field: jump farther (higher). Track: run faster (lower).
            return isFieldEvent ? currentPB + improvement : currentPB - improvement;
        }
    }
}
