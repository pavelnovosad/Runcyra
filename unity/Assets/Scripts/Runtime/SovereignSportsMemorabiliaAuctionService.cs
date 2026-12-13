using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Sovereign Sports Memorabilia & Gold Spike Luxury Auction Service.
    /// Manages high-profile international auctions (Sotheby's / Christie's) of the athlete's legendary competition artifacts:
    /// Signed World Record gold-plated spikes, Olympic final relay batons, 500,000 EC charitable proceeds, and +50% Cultural Prestige.
    /// </summary>
    public class SovereignSportsMemorabiliaAuctionService : MonoBehaviour
    {
        [System.Serializable]
        public struct AuctionGalaReport
        {
            public string artifactLotName;       // e.g. "Signed Olympic Gold 9.58s Spikes"
            public float winningBidEc;           // e.g. 500,000 EC
            public float charitableDonationPct;  // 80.0%
            public float culturalPrestigeBonusPct;// +50.0%
            public bool isSothebysCertified;
            public string auctionManifest;
        }

        /// <summary>
        /// Pure static calculation of sports memorabilia auction proceeds and cultural impact.
        /// </summary>
        public static AuctionGalaReport HostMemorabiliaAuction(
            string itemName,
            int careerOlympicGolds,
            bool hasWorldRecord)
        {
            float bid = (careerOlympicGolds * 80000f) + (hasWorldRecord ? 180000f : 50000f);
            float prestige = Mathf.Clamp(30.0f + (careerOlympicGolds * 5.0f), 30.0f, 50.0f);

            string manifest = $"LUXURY AUCTION [{itemName}]: Hammer Price: {bid:N0} EC | 80% Donated to Youth Foundations | Cultural Prestige: +{prestige:F0}% [CERTIFIED]";

            return new AuctionGalaReport
            {
                artifactLotName = itemName,
                winningBidEc = bid,
                charitableDonationPct = 80.0f,
                culturalPrestigeBonusPct = prestige,
                isSothebysCertified = true,
                auctionManifest = manifest
            };
        }
    }
}
