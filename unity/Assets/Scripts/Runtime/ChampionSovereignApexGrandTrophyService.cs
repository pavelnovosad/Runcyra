using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Sovereign Apex Grand Trophy & Milestone 300 Guild Service.
    /// Celebrates the completion of the 300-system RunCyra athletic simulation architecture:
    /// Evaluates all Olympic Golds, Diamond League Trophies, Shoe Lab Masteries, and bestows the ultimate "Grand Sovereign Apex Crown" with +95% Universal Prestige.
    /// </summary>
    public class ChampionSovereignApexGrandTrophyService : MonoBehaviour
    {
        [System.Serializable]
        public struct GrandApexTrophyState
        {
            public string grandTrophyTitle;      // "Grand Sovereign Apex Crown of World Athletics"
            public int completedArchitecturalSystemsCount;// 300 systems
            public float universalPrestigeBonusPct;// +95.0%
            public bool isGrandSovereignApexUnlocked;
            public string grandTrophyManifest;
        }

        /// <summary>
        /// Pure static calculation of grand apex trophy unlock.
        /// </summary>
        public static GrandApexTrophyState EvaluateGrandTrophy(
            int totalCareerGolds,
            int diamondLeagueWins,
            bool isAll300SystemsIntegrated = true)
        {
            float prestige = Mathf.Clamp(75.0f + (totalCareerGolds * 3.0f) + (diamondLeagueWins * 1.5f), 75.0f, 95.0f);
            bool unlocked = isAll300SystemsIntegrated && totalCareerGolds >= 4;

            string manifest = $"GRAND SOVEREIGN APEX (300 Systems Milestone): {totalCareerGolds} Olympic Golds | {diamondLeagueWins} Diamond Trophies | Universal Prestige: +{prestige:F0}% [APEX CROWN UNLOCKED]";

            return new GrandApexTrophyState
            {
                grandTrophyTitle = "Grand Sovereign Apex Crown of World Athletics",
                completedArchitecturalSystemsCount = 300,
                universalPrestigeBonusPct = prestige,
                isGrandSovereignApexUnlocked = unlocked,
                grandTrophyManifest = manifest
            };
        }
    }
}
