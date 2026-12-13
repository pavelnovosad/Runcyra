using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    public enum CrateTier
    {
        BronzeStarter,
        DiamondLeaguePro,
        OlympicGoldVault
    }

    [Serializable]
    public class CollectorItemListing
    {
        public string listingId;
        public string itemName;
        public string serialNumber; // e.g. "#007 / 100"
        public int currentBidCoins;
        public int buyNowCoins;
        public float timeRemainingSeconds;
        public string sellerName;
    }

    [Serializable]
    public class WindTunnelTestResult
    {
        public float airspeedKmh = 45.0f;
        public float dragCoefficientCd = 0.72f;
        public float frontalAreaM2 = 0.51f;
        public float aerodynamicDragForceNewtons = 18.5f;
        public float estimatedTimeSavedOn100mSeconds = 0.068f;
        public string aeroRating = "A+ OLYMPIC GRADE";
    }

    /// <summary>
    /// Master Wind-Tunnel Testing, Mystery Crates, and Collector's Auction Marketplace Engine.
    /// Simulates CFD smoke streaklines, drag coefficient Cd validation, and limited edition drops.
    /// </summary>
    public class WindTunnelAndAuctionManager : MonoBehaviour
    {
        public static WindTunnelAndAuctionManager Instance { get; private set; }

        [Header("Wind Tunnel CFD Simulation")]
        public WindTunnelTestResult latestTestResult = new WindTunnelTestResult();
        public bool isWindTunnelRunning = false;

        [Header("Collector's Auction Exchange")]
        public List<CollectorItemListing> activeAuctionListings = new List<CollectorItemListing>();

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeAuctionListings();
        }

        public void InitializeAuctionListings()
        {
            activeAuctionListings.Clear();

            activeAuctionListings.Add(new CollectorItemListing {
                listingId = "auc_bolt_berlin_2009",
                itemName = "⚡ Usain Bolt 2009 Berlin 9.58s Commemorative Spikes",
                serialNumber = "#009 / 100",
                currentBidCoins = 75000,
                buyNowCoins = 120000,
                timeRemainingSeconds = 7200f,
                sellerName = "DiamondLeague_Vault"
            });

            activeAuctionListings.Add(new CollectorItemListing {
                listingId = "auc_duplantis_625_pole",
                itemName = "🎪 Mondo Duplantis 6.25m World Record Carbon Pole",
                serialNumber = "#001 / 025",
                currentBidCoins = 90000,
                buyNowCoins = 150000,
                timeRemainingSeconds = 10800f,
                sellerName = "WorldAthletics_Archive"
            });
        }

        public WindTunnelTestResult RunWindTunnelTest(float suitAeroBonusPercent, float eyewearAeroBonusPercent)
        {
            isWindTunnelRunning = true;

            float baselineCd = 0.85f;
            float totalAeroReduction = suitAeroBonusPercent + eyewearAeroBonusPercent;

            latestTestResult.dragCoefficientCd = baselineCd * (1.0f - (totalAeroReduction / 100.0f));
            latestTestResult.frontalAreaM2 = 0.51f;

            // Fd = 0.5 * rho * A * Cd * v^2 (at 45 km/h = 12.5 m/s)
            float speedMps = 12.5f;
            latestTestResult.aerodynamicDragForceNewtons = 0.5f * 1.204f * latestTestResult.frontalAreaM2 * latestTestResult.dragCoefficientCd * Mathf.Pow(speedMps, 2.0f);

            // Time saved on 100m: delta_t approx = (delta_Fd / F_propulsion) * total_time
            latestTestResult.estimatedTimeSavedOn100mSeconds = (totalAeroReduction * 0.012f);
            latestTestResult.aeroRating = (latestTestResult.dragCoefficientCd < 0.72f) ? "S+ HYPERSONIC ELITE" : "A+ OLYMPIC GRADE";

            Debug.Log($"[WindTunnel] 💨 Test dokončen! Cd: {latestTestResult.dragCoefficientCd:F3} | Časová úspora na 100m: -{latestTestResult.estimatedTimeSavedOn100mSeconds:F3}s!");
            return latestTestResult;
        }

        public bool OpenMysteryCrate(CrateTier tier, out string rewardName, out int coinsReward, out int gemsReward)
        {
            rewardName = "";
            coinsReward = 0;
            gemsReward = 0;

            var shop = ProEquipmentShopManager.Instance;
            if (shop == null) return false;

            int costCoins = (tier == CrateTier.BronzeStarter) ? 5000 : ((tier == CrateTier.DiamondLeaguePro) ? 20000 : 50000);
            if (shop.playerCoins < costCoins) return false;

            shop.playerCoins -= costCoins;

            switch (tier)
            {
                case CrateTier.BronzeStarter:
                    rewardName = "🔋 Tejpovací pásky & Iontový nápoj";
                    coinsReward = UnityEngine.Random.Range(2000, 4000);
                    gemsReward = 5;
                    break;
                case CrateTier.DiamondLeaguePro:
                    rewardName = "🟣 Epické závodní tretry Puma Tokyo Nitro";
                    coinsReward = UnityEngine.Random.Range(8000, 15000);
                    gemsReward = 25;
                    shop.PurchaseItem("spikes_puma_tokyo_nitro");
                    break;
                case CrateTier.OlympicGoldVault:
                    rewardName = "🟡 LEGENDÁRNÍ Adidas Adizero Prime SP3 + 100 Diamantů";
                    coinsReward = UnityEngine.Random.Range(25000, 45000);
                    gemsReward = 100;
                    shop.PurchaseItem("spikes_adidas_sp3_strung");
                    break;
            }

            shop.playerCoins += coinsReward;
            shop.playerGems += gemsReward;

            Debug.Log($"[CrateOpening] 📦 Otevřen balíček {tier}! Odměna: {rewardName} (+{coinsReward:N0} mincí, +{gemsReward} diamantů)!");
            return true;
        }
    }
}
