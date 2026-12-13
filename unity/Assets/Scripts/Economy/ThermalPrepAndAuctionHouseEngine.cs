using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    public enum ThermalConditioningMode
    {
        StandardAmbient,         // Bez úpravy
        CryoChill4Degrees,       // Zchlazení pěny na 4°C (vyšší tuhost odrazu v horku)
        CarbonPreHeat32Degrees   // Předehřev karbonu na 32°C (maximální flexibilita v chladu)
    }

    [Serializable]
    public class LiveAuctionBiddingItem
    {
        public string auctionId;
        public string itemName;
        public int currentHighBidCoins;
        public string currentHighBidderName;
        public float timerSeconds;
        public bool isPlayerWinning;
    }

    /// <summary>
    /// Master Thermal Conditioning, Dynamic AI Live Auction House, and Equipment Insurance Engine.
    /// Manages shoe foam temperature prep, live AI rival bidding wars, and gear warranties.
    /// </summary>
    public class ThermalPrepAndAuctionHouseEngine : MonoBehaviour
    {
        public static ThermalPrepAndAuctionHouseEngine Instance { get; private set; }

        [Header("Thermal Conditioning Chamber")]
        public ThermalConditioningMode activeConditioning = ThermalConditioningMode.StandardAmbient;
        public float thermalBoostActiveTimerSeconds = 0.0f;

        [Header("Live AI Auction Bids")]
        public List<LiveAuctionBiddingItem> liveAuctions = new List<LiveAuctionBiddingItem>();

        [Header("Equipment Insurance")]
        public bool isOlympicGearInsured = true;
        public int insuranceCostPerSeason = 5000;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeLiveAuctions();
        }

        private void Update()
        {
            // Update thermal timer
            if (thermalBoostActiveTimerSeconds > 0.0f)
            {
                thermalBoostActiveTimerSeconds -= Time.deltaTime;
                if (thermalBoostActiveTimerSeconds <= 0.0f)
                {
                    activeConditioning = ThermalConditioningMode.StandardAmbient;
                }
            }

            // Simulate live AI rival bidding
            foreach (var auc in liveAuctions)
            {
                if (auc.timerSeconds > 0.0f)
                {
                    auc.timerSeconds -= Time.deltaTime;

                    // AI occasionally outbids
                    if (!auc.isPlayerWinning && UnityEngine.Random.value < 0.005f)
                    {
                        auc.currentHighBidCoins += UnityEngine.Random.Range(500, 2500);
                        auc.currentHighBidderName = "AI_SprintRival_" + UnityEngine.Random.Range(10, 99);
                    }
                }
            }
        }

        public void InitializeLiveAuctions()
        {
            liveAuctions.Clear();
            liveAuctions.Add(new LiveAuctionBiddingItem {
                auctionId = "auc_tokyo_gold_1of1",
                itemName = "👑 Tokyo 2026 Grand Prix 1-of-1 Prototype Spike",
                currentHighBidCoins = 42000,
                currentHighBidderName = "Noah_Lyles_Fan",
                timerSeconds = 300f,
                isPlayerWinning = false
            });
        }

        public bool ApplyThermalConditioning(ThermalConditioningMode mode, int costCoins)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerCoins < costCoins) return false;

            shop.playerCoins -= costCoins;
            activeConditioning = mode;
            thermalBoostActiveTimerSeconds = 3600f; // 1 hour boost

            Debug.Log($"[ThermalLab] ❄️🔥 Temperace treter dokončena: {mode}!");
            return true;
        }

        public bool PlacePlayerBid(string auctionId, int bidAmountCoins)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerCoins < bidAmountCoins) return false;

            var auc = liveAuctions.Find(x => x.auctionId == auctionId);
            if (auc == null || bidAmountCoins <= auc.currentHighBidCoins) return false;

            shop.playerCoins -= bidAmountCoins;
            auc.currentHighBidCoins = bidAmountCoins;
            auc.currentHighBidderName = "Pavel Novosad (Ty)";
            auc.isPlayerWinning = true;

            Debug.Log($"[AuctionHouse] 🔨 Příhoz {bidAmountCoins:N0} mincí na '{auc.itemName}' úspěšný! Vedeš aukci!");
            return true;
        }
    }
}
