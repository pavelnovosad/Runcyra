using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA All-Time Athletics Historical Legends Duel & Masterclass Engine.
    /// Enables direct asynchronous 1v1 duels against peak historical legend avatars:
    /// Usain Bolt (9.58s Berlin 2009), Jan Železný (98.48m Jena 1996), Michael Johnson (43.18s Seville 1999),
    /// and Carl Lewis (9.92s Seoul 1988), unlocking exclusive legendary masterclass perks upon victory.
    /// </summary>
    public class AllTimeLegendsHistoricalDuelService : MonoBehaviour
    {
        public enum LegendHistoricalAvatar
        {
            UsainBolt_Berlin2009,
            JanZelezny_Jena1996,
            MichaelJohnson_Seville1999,
            CarlLewis_Seoul1988
        }

        [System.Serializable]
        public struct LegendDuelResult
        {
            public LegendHistoricalAvatar legendFaced;
            public string legendDisplayName;
            public float legendBenchmarkRecord;    // e.g. 9.58s or 98.48m
            public float userPerformanceScore;     // e.g. 9.55s or 99.10m
            public bool isUserVictorious;
            public float marginOfVictoryDelta;     // Delta in seconds / meters
            public string masterclassPerkUnlocked; // e.g. "Bolt's 2.70m Stride Overdrive Perk"
            public string duelBroadcastReport;
        }

        /// <summary>
        /// Pure static resolution of a legend duel matchup and perk reward.
        /// </summary>
        public static LegendDuelResult ResolveLegendDuel(
            LegendHistoricalAvatar legend,
            float userScore)
        {
            string name;
            float benchmark;
            bool isTimedTrackEvent = true;
            string perk;

            switch (legend)
            {
                case LegendHistoricalAvatar.JanZelezny_Jena1996:
                    name = "Jan Železný (Jena 1996)";
                    benchmark = 98.48f; // meters
                    isTimedTrackEvent = false;
                    perk = "Železný's Elastic Javelin Whiplash Perk (+8% Throw Velocity)";
                    break;

                case LegendHistoricalAvatar.MichaelJohnson_Seville1999:
                    name = "Michael Johnson (Seville 1999)";
                    benchmark = 43.18f; // seconds
                    isTimedTrackEvent = true;
                    perk = "Johnson's Golden Upright Cadence (+6% Stamina Conservation)";
                    break;

                case LegendHistoricalAvatar.CarlLewis_Seoul1988:
                    name = "Carl Lewis (Seoul 1988)";
                    benchmark = 9.92f;
                    isTimedTrackEvent = true;
                    perk = "Lewis's Dual Mastery (Sprint-Jump Synergy +10%)";
                    break;

                case LegendHistoricalAvatar.UsainBolt_Berlin2009:
                default:
                    name = "Usain Bolt (Berlin 2009)";
                    benchmark = 9.58f; // seconds
                    isTimedTrackEvent = true;
                    perk = "Bolt's 41-Stride Hyperdrive (+5% Max Sprint Velocity)";
                    break;
            }

            bool won = isTimedTrackEvent
                ? (userScore < benchmark) // Faster is better
                : (userScore > benchmark); // Further is better

            float delta = isTimedTrackEvent ? (benchmark - userScore) : (userScore - benchmark);

            string report = won
                ? $"🏆 LEGENDARY TRIUMPH: You defeated {name}! Your mark: {userScore:F2} vs Benchmark: {benchmark:F2}. UNLOCKED: {perk}"
                : $"Honorable Duel: {name} benchmark {benchmark:F2} holds strong against your {userScore:F2}.";

            return new LegendDuelResult
            {
                legendFaced = legend,
                legendDisplayName = name,
                legendBenchmarkRecord = benchmark,
                userPerformanceScore = userScore,
                isUserVictorious = won,
                marginOfVictoryDelta = delta,
                masterclassPerkUnlocked = won ? perk : "None (Defeat Required)",
                duelBroadcastReport = report
            };
        }
    }
}
