using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    public enum SpikePinType
    {
        Pyramid7mmStandard,       // 7mm standardní jehlanové hroty (univerzální)
        ChristmasTree9mmWetTrack, // 9mm stupňovité stromečkové hroty (mokrý tartan, max trakce)
        Ceramic6mmDryTrack,       // 6mm keramické hroty (suchá trať, minimální odpor)
        TungstenCarbidePro        // Wolfram-karbidové nezničitelné hroty (+3% návratnost energie)
    }

    [Serializable]
    public class BrandSponsorshipContract
    {
        public string sponsorId; // "nike", "puma", "adidas", "oakley"
        public string brandName;
        public string brandLogoEmoji;
        public int requiredReputationTier;
        public int signingBonusCoins;
        public float brandDiscountPercent; // e.g. 25% discount on brand items
        public int victoryBonusCoinsPerWin;
        public bool isSigned;
        public string exclusiveKitReward;
    }

    [Serializable]
    public class DailyFlashDeal
    {
        public string itemId;
        public float discountPercent; // e.g. 40% OFF
        public float remainingTimeSeconds;
        public bool isPurchased;
    }

    [Serializable]
    public class CustomKitDesignData
    {
        public Color primaryFabricColor = new Color(0.85f, 0.15f, 0.2f);
        public Color secondaryAccentColor = new Color(0.1f, 0.3f, 0.85f);
        public int customBibNumber = 7;
        public string athleteNameTag = "NOVOSAD";
        public bool showGoldTrim = true;
    }

    /// <summary>
    /// Master Spike Pins Tuning, Brand Sponsorship Contracts, and Custom Kit Designer Engine.
    /// Manages interchangeable sprint pins, brand signing bonuses, daily flash market, and uniform decals.
    /// </summary>
    public class SpikeTuningAndSponsorshipManager : MonoBehaviour
    {
        public static SpikeTuningAndSponsorshipManager Instance { get; private set; }

        [Header("Active Spike Pins Setup")]
        public SpikePinType currentPinType = SpikePinType.Pyramid7mmStandard;
        public float pinSharpnessPercent = 100.0f; // Drops with races run, sharpened at shop

        [Header("Brand Sponsorship Contracts")]
        public List<BrandSponsorshipContract> sponsorships = new List<BrandSponsorshipContract>();
        public string activeSignedSponsorId = "";

        [Header("Daily Flash Market")]
        public List<DailyFlashDeal> dailyFlashDeals = new List<DailyFlashDeal>();
        public float dailyRotationTimer = 14400f; // 4-hour rotation

        [Header("Custom Race Kit Design")]
        public CustomKitDesignData playerCustomKit = new CustomKitDesignData();

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeSponsorships();
            InitializeFlashDeals();
        }

        private void Update()
        {
            if (dailyRotationTimer > 0f)
            {
                dailyRotationTimer -= Time.deltaTime;
                if (dailyRotationTimer <= 0f)
                {
                    dailyRotationTimer = 14400f;
                    InitializeFlashDeals(); // Reroll deals
                }
            }
        }

        public void InitializeSponsorships()
        {
            sponsorships.Clear();

            sponsorships.Add(new BrandSponsorshipContract {
                sponsorId = "nike_pro", brandName = "Nike Pro Athletics", brandLogoEmoji = "✔️",
                requiredReputationTier = 1, signingBonusCoins = 15000, brandDiscountPercent = 25.0f,
                victoryBonusCoinsPerWin = 5000, isSigned = true, exclusiveKitReward = "Nike Olympic Gold Elite Kit"
            });

            sponsorships.Add(new BrandSponsorshipContract {
                sponsorId = "puma_fastr", brandName = "Puma Fast-R Club", brandLogoEmoji = "🐆",
                requiredReputationTier = 2, signingBonusCoins = 30000, brandDiscountPercent = 30.0f,
                victoryBonusCoinsPerWin = 7500, isSigned = false, exclusiveKitReward = "Puma Tokyo Bolt Speedsuit"
            });

            sponsorships.Add(new BrandSponsorshipContract {
                sponsorId = "adidas_adizero", brandName = "Adidas Adizero Squad", brandLogoEmoji = "👟",
                requiredReputationTier = 3, signingBonusCoins = 50000, brandDiscountPercent = 35.0f,
                victoryBonusCoinsPerWin = 12000, isSigned = false, exclusiveKitReward = "Adidas Prime Strung Carbon Suit"
            });
        }

        public void InitializeFlashDeals()
        {
            dailyFlashDeals.Clear();
            dailyFlashDeals.Add(new DailyFlashDeal { itemId = "spikes_adidas_sp3_strung", discountPercent = 35.0f, remainingTimeSeconds = 14400f, isPurchased = false });
            dailyFlashDeals.Add(new DailyFlashDeal { itemId = "suit_cyra_biokevlar", discountPercent = 45.0f, remainingTimeSeconds = 14400f, isPurchased = false });
            dailyFlashDeals.Add(new DailyFlashDeal { itemId = "shades_carbon_hud", discountPercent = 50.0f, remainingTimeSeconds = 14400f, isPurchased = false });
        }

        public bool SignSponsorshipContract(string sponsorId)
        {
            var sponsor = sponsorships.Find(x => x.sponsorId == sponsorId);
            if (sponsor == null || sponsor.isSigned) return false;

            // Unsign others
            foreach (var s in sponsorships) s.isSigned = false;

            sponsor.isSigned = true;
            activeSignedSponsorId = sponsorId;

            // Award signing bonus
            if (ProEquipmentShopManager.Instance != null)
            {
                ProEquipmentShopManager.Instance.playerCoins += sponsor.signingBonusCoins;
            }

            Debug.Log($"[Sponsorship] ✍️ Podepsána sponzorská smlouva s '{sponsor.brandName}'! Bonus: +{sponsor.signingBonusCoins:N0} mincí!");
            return true;
        }

        public void TuneSpikePins(SpikePinType newPinType)
        {
            currentPinType = newPinType;
            pinSharpnessPercent = 100.0f;
            Debug.Log($"[SpikeTuning] 🔧 Nasazeny hroty: '{newPinType}' (Ostrost: 100%)");
        }

        public void UpdateCustomKit(Color primary, Color secondary, int bibNumber, string nameTag)
        {
            playerCustomKit.primaryFabricColor = primary;
            playerCustomKit.secondaryAccentColor = secondary;
            playerCustomKit.customBibNumber = bibNumber;
            playerCustomKit.athleteNameTag = nameTag;
            Debug.Log($"[CustomKit] 🎨 Vlastní dres upraven: Číslo {bibNumber} | Jmenovka '{nameTag}'");
        }
    }
}
