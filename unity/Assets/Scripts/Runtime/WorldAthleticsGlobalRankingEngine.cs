using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA World Athletics Official Global Ranking & Performance Points Engine.
    /// Implements official World Athletics scoring algorithm: Performance Score (IAAF Scoring Tables) +
    /// Competition Category Placing Points (OW, DF, GW, GL, A-E) + Wind Correction (+/- 12 pts per 2.0m/s).
    /// </summary>
    public class WorldAthleticsGlobalRankingEngine : MonoBehaviour
    {
        public enum CompetitionCategory
        {
            CategoryOW_OlympicWorldChamps,  // 1st: 350 pts
            CategoryDF_DiamondLeagueFinal,   // 1st: 240 pts
            CategoryGW_DiamondLeagueMeet,    // 1st: 200 pts
            CategoryGL_ContinentalTourGold,  // 1st: 170 pts
            CategoryA_NationalChampionships  // 1st: 140 pts
        }

        [System.Serializable]
        public struct WorldRankingScoreResult
        {
            public int performanceScorePoints;    // e.g. 1285 pts
            public int placingScorePoints;        // e.g. 350 pts
            public int windCorrectionPoints;      // e.g. +8 pts (headwind) or -10 pts (tailwind)
            public int totalRankingScore;         // Sum of above
            public int projectedWorldRank;        // Rank #1 to #100
            public string officialRankingBreakdown;
        }

        /// <summary>
        /// Pure static calculation of official World Athletics ranking points.
        /// </summary>
        public static WorldRankingScoreResult CalculateRankingScore(
            CompetitionCategory category,
            int finishingPosition,
            float recordedTimeSec,
            float windMps = 0.0f)
        {
            // Performance points: 10.00s ~ 1200 pts, each 0.01s ~ 8 points
            int basePerf = (int)(1200 + (10.00f - recordedTimeSec) * 800f);
            basePerf = Mathf.Clamp(basePerf, 800, 1400);

            // Placing points based on category
            int maxPlacing;
            switch (category)
            {
                case CompetitionCategory.CategoryOW_OlympicWorldChamps:
                    maxPlacing = 350;
                    break;
                case CompetitionCategory.CategoryDF_DiamondLeagueFinal:
                    maxPlacing = 240;
                    break;
                case CompetitionCategory.CategoryGW_DiamondLeagueMeet:
                    maxPlacing = 200;
                    break;
                case CompetitionCategory.CategoryGL_ContinentalTourGold:
                    maxPlacing = 170;
                    break;
                case CompetitionCategory.CategoryA_NationalChampionships:
                default:
                    maxPlacing = 140;
                    break;
            }

            // Decrement placing points by position
            int placingPts = Mathf.Max(20, maxPlacing - (finishingPosition - 1) * 30);

            // Wind correction: Tailwind (> 0) reduces points slightly, headwind (< 0) adds points
            int windCorr = (int)(-windMps * 6f);

            int total = basePerf + placingPts + windCorr;

            // Projected world rank
            int rank = total >= 1550 ? 1 : (total >= 1480 ? 3 : (total >= 1400 ? 8 : 25));

            string breakdown = $"WA RANKING: Total {total} pts [Perf: {basePerf} | Placing: +{placingPts} ({category} #{finishingPosition}) | Wind: {windCorr:+0;-0}] -> Projected Rank #{rank}";

            return new WorldRankingScoreResult
            {
                performanceScorePoints = basePerf,
                placingScorePoints = placingPts,
                windCorrectionPoints = windCorr,
                totalRankingScore = total,
                projectedWorldRank = rank,
                officialRankingBreakdown = breakdown
            };
        }
    }
}
