using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Private Estate Trophy Museum & Vault Gallery Service.
    /// Manages the athlete's personal architectural museum wing: Diamond League crystal trophies,
    /// Olympic gold medals vault, signed World Record spikes on display, and lifelong legacy dividend revenue (50,000 EC/week).
    /// </summary>
    public class ChampionPrivateMuseumPlazaService : MonoBehaviour
    {
        [System.Serializable]
        public struct PrivateMuseumState
        {
            public string museumWingName;          // e.g. "The Pantheon of Cyra"
            public int totalTrophiesOnDisplay;     // e.g. 24 trophies
            public int goldMedalsInVault;          // e.g. 5 medals
            public float weeklyLegacyDividendEc;  // 50,000 EC
            public float estatePrestigeMultiplier; // 1.35x (+35%)
            public string museumExhibitionReport;
        }

        /// <summary>
        /// Pure static evaluation of private trophy museum exhibition and legacy revenue.
        /// </summary>
        public static PrivateMuseumState EvaluatePrivateMuseum(
            int totalTrophies,
            int goldMedals)
        {
            float dividend = (totalTrophies * 1200f) + (goldMedals * 6500f);
            float prestige = 1.0f + Mathf.Clamp(totalTrophies * 0.015f + goldMedals * 0.04f, 0f, 0.40f);

            string report = $"PRIVATE TROPHY MUSEUM: {totalTrophies} Trophies & {goldMedals} Olympic Golds on Display | Legacy Dividend: {dividend:N0} EC/week (Prestige x{prestige:F2})";

            return new PrivateMuseumState
            {
                museumWingName = "The Pantheon of Cyra • Grand Trophy Gallery",
                totalTrophiesOnDisplay = totalTrophies,
                goldMedalsInVault = goldMedals,
                weeklyLegacyDividendEc = dividend,
                estatePrestigeMultiplier = prestige,
                museumExhibitionReport = report
            };
        }
    }
}
