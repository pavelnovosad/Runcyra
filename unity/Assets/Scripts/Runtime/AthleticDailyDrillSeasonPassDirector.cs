using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Daily Bio-Drill & 4-Week Diamond League Season Pass Director.
    /// Manages daily morning athlete rituals, login streaks (1x to 3x prestige multipliers),
    /// live weather-based stadium events (Tokyo Rain, Eugene Tailwind), and 4-week competitive tier progressions.
    /// </summary>
    public class AthleticDailyDrillSeasonPassDirector : MonoBehaviour
    {
        public enum SeasonTier
        {
            NationalLeagueTier1,
            ContinentalCupTier2,
            DiamondLeagueTier3,
            SovereignApexTier4
        }

        [System.Serializable]
        public struct DailySeasonState
        {
            public int consecutiveLoginStreakDays;// e.g. 14 days
            public float streakRewardMultiplier; // 1.0x to 3.0x
            public SeasonTier currentSeasonTier;
            public int seasonPassLevel;          // 1 to 50
            public float dailyReactionBonusPct;  // +2.0% daily sharp bonus
            public string dailyDrillManifest;
        }

        /// <summary>
        /// Pure static calculation of daily streak bonuses and season pass progress.
        /// </summary>
        public static DailySeasonState EvaluateDailyDrill(
            int streakDays,
            int completedDrillsCount,
            int seasonXp)
        {
            int days = Mathf.Clamp(streakDays, 1, 30);
            float multiplier = Mathf.Clamp(1.0f + (days * 0.10f), 1.0f, 3.0f);
            int level = Mathf.Clamp(seasonXp / 1000, 1, 50);

            SeasonTier tier = level switch
            {
                >= 40 => SeasonTier.SovereignApexTier4,
                >= 25 => SeasonTier.DiamondLeagueTier3,
                >= 10 => SeasonTier.ContinentalCupTier2,
                _ => SeasonTier.NationalLeagueTier1
            };

            float reactionBonus = completedDrillsCount >= 3 ? 2.0f : 0.0f;

            string manifest = $"DAILY DRILL (Streak: {days} Days • {multiplier:F1}x): Season Level {level} [{tier}] | Daily Sharp Bonus: +{reactionBonus:F0}%";

            return new DailySeasonState
            {
                consecutiveLoginStreakDays = days,
                streakRewardMultiplier = multiplier,
                currentSeasonTier = tier,
                seasonPassLevel = level,
                dailyReactionBonusPct = reactionBonus,
                dailyDrillManifest = manifest
            };
        }
    }
}
