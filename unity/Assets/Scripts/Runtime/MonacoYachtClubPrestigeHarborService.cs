using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Monaco Yacht Club Prestige Harbor & Billionaire Syndicate Service.
    /// Simulates ultra-luxury lifestyle at the Monaco Diamond League (Herculis meeting):
    /// 75m mega-yacht berth in Port Hercule, high-stakes billionaire sponsorship syndicates, and +30% VIP prestige aura.
    /// </summary>
    public class MonacoYachtClubPrestigeHarborService : MonoBehaviour
    {
        [System.Serializable]
        public struct MonacoYachtSuiteState
        {
            public string megaYachtVesselName;     // e.g. "M/Y CYRA SPEED • 75m"
            public string portBerthLocation;       // "Port Hercule • Quai des États-Unis"
            public bool isBillionaireSyndicateUnlocked;
            public float weeklyLuxuryDividendEc;  // 35,000 EC
            public int weeklyDiamondRoyalty;      // 10 Diamonds
            public float clubPrestigeMultiplier;  // 1.30x (+30%)
            public string lifestyleStatusReport;
        }

        /// <summary>
        /// Pure static calculation of Monaco Yacht Club harbor suite perks.
        /// </summary>
        public static MonacoYachtSuiteState EvaluateMonacoYachtSuite(
            int totalCareerGoldMedals,
            long totalPrestigeScore)
        {
            bool unlocked = totalCareerGoldMedals >= 5 || totalPrestigeScore >= 10000;

            float dividend = unlocked ? 35000f : 0f;
            int diamonds = unlocked ? 10 : 0;
            float prestigeMult = unlocked ? 1.30f : 1.0f;

            string report = unlocked
                ? "MONACO YACHT CLUB VIP: M/Y CYRA SPEED (75m) Berther at Port Hercule | Prestige +30% | Billionaire Syndicate Active"
                : "PORT HERCULE RESTRICTED: Requires 5 Gold Medals or 10,000 Prestige Points to anchor in Monaco VIP Basin.";

            return new MonacoYachtSuiteState
            {
                megaYachtVesselName = "M/Y CYRA SPEED • 75m Tri-Deck",
                portBerthLocation = "Port Hercule • Quai des États-Unis (Monaco)",
                isBillionaireSyndicateUnlocked = unlocked,
                weeklyLuxuryDividendEc = dividend,
                weeklyDiamondRoyalty = diamonds,
                clubPrestigeMultiplier = prestigeMult,
                lifestyleStatusReport = report
            };
        }
    }
}
