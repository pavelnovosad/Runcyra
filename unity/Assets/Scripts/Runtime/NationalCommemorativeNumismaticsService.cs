using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA National Commemorative Numismatics & Postage Stamp Honor Service.
    /// Simulates sovereign national honors bestowed upon legendary Olympic champions:
    /// Minting of an official 24K Gold 100€ Commemorative Coin, national postal stamp philatelic release,
    /// and permanent +50% National Icon Karma status in world sports history.
    /// </summary>
    public class NationalCommemorativeNumismaticsService : MonoBehaviour
    {
        [System.Serializable]
        public struct CommemorativeIssueState
        {
            public string issuingNationState;    // e.g. "Czech Republic / International Olympic Committee"
            public string goldCoinFaceDesign;    // "Olympic Gold Sprint Victory Silhouette • 24K Gold"
            public int totalCoinsMinted;         // 10,000 limited proof edition
            public bool isPostageStampIssued;    // True
            public float nationalIconKarmaBoostPct;// +50.0%
            public string officialGovernmentDecree;
        }

        /// <summary>
        /// Pure static calculation of sovereign numismatic commemorative release eligibility.
        /// </summary>
        public static CommemorativeIssueState IssueCommemorativeHonor(
            string nation,
            int totalCareerGolds,
            bool hasWorldRecord)
        {
            bool eligible = totalCareerGolds >= 2 || hasWorldRecord;
            int coins = eligible ? 10000 : 0;
            float karma = eligible ? 50.0f : 0.0f;

            string decree = eligible
                ? $"NATIONAL HONOR DECREE: The Central Bank of {nation} has minted 10,000 limited 24K Gold Coins & official postage stamps honoring the Olympic Champion (+50% National Karma)."
                : "HONOR PENDING: Requires at least 2 Olympic Gold Medals or a ratified World Record.";

            return new CommemorativeIssueState
            {
                issuingNationState = nation,
                goldCoinFaceDesign = "Olympic Gold Sprint Victory Silhouette • 24K Pure Gold Proof",
                totalCoinsMinted = coins,
                isPostageStampIssued = eligible,
                nationalIconKarmaBoostPct = karma,
                officialGovernmentDecree = decree
            };
        }
    }
}
