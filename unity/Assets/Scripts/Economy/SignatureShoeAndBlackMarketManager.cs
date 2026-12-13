using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class AthleteSignatureShoeLine
    {
        public string shoeLineName = "Novosad Cyber-Sprint V1";
        public string signatureLogoEmoji = "⚡👑";
        public float baseCarbonStiffnessNm2 = 58.5f;
        public int unitsSoldToAiAthletes = 4250;
        public int royaltyEarningsPerDayCoins = 12500;
        public bool isSignatureLineLaunched = false;
    }

    [Serializable]
    public class BlackMarketPrototypeItem
    {
        public string prototypeId;
        public string prototypeName;
        public float illegalSpeedBonusPercent = 8.5f; // Extreme speed boost
        public float refereeInspectionRiskPercent = 15.0f; // Risk of disqualification
        public int blackMarketCostCoins = 80000;
        public bool isPurchased;
    }

    [Serializable]
    public class TrophyCaseShoeEntry
    {
        public string eventName;
        public string winningTimeSeconds;
        public string shoeModelName;
        public string goldMedalDate;
    }

    /// <summary>
    /// Master Signature Shoe Line Creation, Black Market Prototypes, and Trophy Case Engine.
    /// Manages player-created shoe licensing royalties, risky black market prototypes, and Olympic trophy displays.
    /// </summary>
    public class SignatureShoeAndBlackMarketManager : MonoBehaviour
    {
        public static SignatureShoeAndBlackMarketManager Instance { get; private set; }

        [Header("Athlete Signature Shoe Line")]
        public AthleteSignatureShoeLine playerSignatureShoe = new AthleteSignatureShoeLine();

        [Header("Black Market Prototypes")]
        public List<BlackMarketPrototypeItem> blackMarketCatalog = new List<BlackMarketPrototypeItem>();

        [Header("Trophy Case Showcase")]
        public List<TrophyCaseShoeEntry> trophyCaseEntries = new List<TrophyCaseShoeEntry>();

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeBlackMarket();
            InitializeTrophyCase();
        }

        public void InitializeBlackMarket()
        {
            blackMarketCatalog.Clear();
            blackMarketCatalog.Add(new BlackMarketPrototypeItem {
                prototypeId = "proto_titanium_coil_spikes",
                prototypeName = "☣️ Titanium Spring-Coil Zero-Drag Prototype",
                illegalSpeedBonusPercent = 8.5f,
                refereeInspectionRiskPercent = 18.0f,
                blackMarketCostCoins = 75000,
                isPurchased = false
            });
            blackMarketCatalog.Add(new BlackMarketPrototypeItem {
                prototypeId = "proto_active_electromagnet_plate",
                prototypeName = "☣️ Active Electro-Magnetic Recoil Carbon Plate",
                illegalSpeedBonusPercent = 11.2f,
                refereeInspectionRiskPercent = 25.0f,
                blackMarketCostCoins = 120000,
                isPurchased = false
            });
        }

        public void InitializeTrophyCase()
        {
            trophyCaseEntries.Clear();
            trophyCaseEntries.Add(new TrophyCaseShoeEntry {
                eventName = "Olympic Games 100m Final",
                winningTimeSeconds = "9.72s (Olympic Gold)",
                shoeModelName = "Nike Air Zoom Maxfly 2 Gold",
                goldMedalDate = "Tokyo 2026"
            });
            trophyCaseEntries.Add(new TrophyCaseShoeEntry {
                eventName = "Herculis Diamond League Final",
                winningTimeSeconds = "9.78s (Meeting Record)",
                shoeModelName = "Adidas Adizero Prime SP3",
                goldMedalDate = "Monaco 2026"
            });
        }

        public bool LaunchPlayerSignatureShoeLine(string shoeName, float carbonStiffness)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerCoins < 50000) return false;

            shop.playerCoins -= 50000;
            playerSignatureShoe.shoeLineName = shoeName;
            playerSignatureShoe.baseCarbonStiffnessNm2 = carbonStiffness;
            playerSignatureShoe.isSignatureLineLaunched = true;
            playerSignatureShoe.unitsSoldToAiAthletes = 1000;

            Debug.Log($"[SignatureLine] 👑 Spuštěna vlastní signature řada '{shoeName}'! Tantiémy: +{playerSignatureShoe.royaltyEarningsPerDayCoins:N0} mincí denně!");
            return true;
        }

        public bool PurchaseBlackMarketPrototype(string prototypeId)
        {
            var shop = ProEquipmentShopManager.Instance;
            var proto = blackMarketCatalog.Find(x => x.prototypeId == prototypeId);
            if (shop == null || proto == null || shop.playerCoins < proto.blackMarketCostCoins) return false;

            shop.playerCoins -= proto.blackMarketCostCoins;
            proto.isPurchased = true;

            Debug.Log($"[BlackMarket] ☣️ Zakoupen nebezpečný prototyp '{proto.prototypeName}' (+{proto.illegalSpeedBonusPercent}% rychlost, riziko DQ {proto.refereeInspectionRiskPercent}%)!");
            return true;
        }
    }
}
