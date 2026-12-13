using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class SeasonPassTierReward
    {
        public int tierLevel;
        public int requiredSeasonXp;
        public string freeRewardName;
        public string premiumRewardName;
        public bool isFreeClaimed;
        public bool isPremiumClaimed;
    }

    [Serializable]
    public class EquipmentBundleOffer
    {
        public string bundleId;
        public string bundleTitle;
        public List<string> includedItemIds = new List<string>();
        public int originalPriceCoins;
        public int discountedPriceCoins;
        public float discountPercent = 20.0f;
        public bool isPurchased;
    }

    /// <summary>
    /// Master Bundle Builder, 30-Tier Season Pass, and Spike Plate Heatmap Engine.
    /// Manages bundled shopping cart discounts, seasonal Diamond League battle pass rewards, and plantar pressure heatmaps.
    /// </summary>
    public class BundleBuilderAndSeasonPassManager : MonoBehaviour
    {
        public static BundleBuilderAndSeasonPassManager Instance { get; private set; }

        [Header("Season Pass Progression")]
        public int currentSeasonXp = 4850;
        public int currentPassTier = 8;
        public bool isPremiumPassUnlocked = true;
        public List<SeasonPassTierReward> seasonPassTiers = new List<SeasonPassTierReward>();

        [Header("Equipment Bundle Offers")]
        public List<EquipmentBundleOffer> bundleOffers = new List<EquipmentBundleOffer>();

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeSeasonPass();
            InitializeBundleOffers();
        }

        public void InitializeSeasonPass()
        {
            seasonPassTiers.Clear();
            for (int i = 1; i <= 30; i++)
            {
                seasonPassTiers.Add(new SeasonPassTierReward {
                    tierLevel = i,
                    requiredSeasonXp = i * 1000,
                    freeRewardName = (i % 5 == 0) ? $"🪙 {i * 5000:N0} Mincí" : $"🔋 {i * 2}x Energetický gel",
                    premiumRewardName = (i == 30) ? "👑 Zlatá koruna mistra světa (VFX Aura)" : $"💎 {i * 10} Diamantů + Legendární skin",
                    isFreeClaimed = (i <= currentPassTier),
                    isPremiumClaimed = (i <= currentPassTier && isPremiumPassUnlocked)
                });
            }
        }

        public void InitializeBundleOffers()
        {
            bundleOffers.Clear();
            bundleOffers.Add(new EquipmentBundleOffer {
                bundleId = "bundle_olympic_gold_master",
                bundleTitle = "👑 Kompletní olympijský zlatý set (Tretra + Kombinéza + Brýle + Hroty)",
                includedItemIds = new List<string> { "spikes_nike_maxfly_gold", "suit_czech_olympic", "shades_oakley_kato" },
                originalPriceCoins = 46500,
                discountedPriceCoins = 37200,
                discountPercent = 20.0f,
                isPurchased = false
            });
            bundleOffers.Add(new EquipmentBundleOffer {
                bundleId = "bundle_wet_weather_survival",
                bundleTitle = "🌧️ Bouřkový balíček pro mokrou trať (Nitro tretry + Bio-Kevlar + 9mm hroty)",
                includedItemIds = new List<string> { "spikes_puma_tokyo_nitro", "suit_cyra_biokevlar" },
                originalPriceCoins = 68000,
                discountedPriceCoins = 51000,
                discountPercent = 25.0f,
                isPurchased = false
            });
        }

        public bool PurchaseBundle(string bundleId)
        {
            var shop = ProEquipmentShopManager.Instance;
            var bundle = bundleOffers.Find(x => x.bundleId == bundleId);
            if (shop == null || bundle == null || shop.playerCoins < bundle.discountedPriceCoins) return false;

            shop.playerCoins -= bundle.discountedPriceCoins;
            bundle.isPurchased = true;

            foreach (var itemId in bundle.includedItemIds)
            {
                shop.PurchaseItem(itemId);
            }

            Debug.Log($"[BundleBuilder] 🎁 Zakoupen výhodný balíček '{bundle.bundleTitle}' s {bundle.discountPercent}% slevou!");
            return true;
        }

        public bool ClaimSeasonPassReward(int tierIndex, bool isPremium)
        {
            if (tierIndex < 0 || tierIndex >= seasonPassTiers.Count) return false;
            var tier = seasonPassTiers[tierIndex];

            if (currentPassTier < tier.tierLevel) return false;

            if (isPremium)
            {
                if (!isPremiumPassUnlocked || tier.isPremiumClaimed) return false;
                tier.isPremiumClaimed = true;
                Debug.Log($"[SeasonPass] 💎 Vyzvednuta Prémiová odměna Tier {tier.tierLevel}: {tier.premiumRewardName}!");
            }
            else
            {
                if (tier.isFreeClaimed) return false;
                tier.isFreeClaimed = true;
                Debug.Log($"[SeasonPass] 🎁 Vyzvednuta Bezplatná odměna Tier {tier.tierLevel}: {tier.freeRewardName}!");
            }
            return true;
        }
    }
}
