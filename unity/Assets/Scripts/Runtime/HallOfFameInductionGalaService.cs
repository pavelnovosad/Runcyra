using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA World Athletics Hall of Fame Monaco Induction Gala Ceremony Service.
    /// Manages the black-tie gala banquet in Monaco, evaluates Hall-of-Fame eligibility (5+ Golds or 2+ WRs),
    /// awards the 24k Golden Spike Lifetime Achievement Trophy, and unlocks lifelong VIP royalties.
    /// </summary>
    public class HallOfFameInductionGalaService : MonoBehaviour
    {
        [System.Serializable]
        public struct GalaInductionReport
        {
            public bool isEligibleForInduction;
            public int careerGolds;
            public int worldRecordsSet;
            public long lifelongWeeklyRoyaltyEc; // e.g. 50,000 EC per week
            public int lifelongWeeklyDiamonds;  // +15 Diamonds per week
            public string honoraryTitleAwarded;  // "Immortal of World Athletics"
            public string galaBanquetSpeech;
        }

        /// <summary>
        /// Pure static evaluation of Hall-of-Fame induction eligibility and rewards.
        /// </summary>
        public static GalaInductionReport EvaluateInduction(
            string athleteName,
            int goldMedals,
            int worldRecords)
        {
            bool eligible = goldMedals >= 5 || worldRecords >= 2;

            long weeklyEc = eligible ? 50000 : 0;
            int weeklyDiamonds = eligible ? 15 : 0;
            string title = eligible
                ? (worldRecords >= 3 ? "Legendary Immortal of Athletics" : "Hall of Fame Grandmaster")
                : "Rising World Class Contender";

            string speech = eligible
                ? $"MONACO GALA 2026: {athleteName} is officially inducted into the World Athletics Hall of Fame! Awarded the 24k Golden Spike Trophy."
                : $"Monaco Gala: {athleteName} recognized for outstanding season performance.";

            return new GalaInductionReport
            {
                isEligibleForInduction = eligible,
                careerGolds = goldMedals,
                worldRecordsSet = worldRecords,
                lifelongWeeklyRoyaltyEc = weeklyEc,
                lifelongWeeklyDiamonds = weeklyDiamonds,
                honoraryTitleAwarded = title,
                galaBanquetSpeech = speech
            };
        }
    }
}
