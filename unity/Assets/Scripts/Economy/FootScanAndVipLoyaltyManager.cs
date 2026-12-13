using System;
using UnityEngine;

namespace RunCyra.Economy
{
    public enum FootArchType
    {
        HighArchSupinator, // Vysoká klenba (potřeba odpružení)
        NeutralEfficiency, // Neutrální klenba (ideální přenos síly)
        FlatFootPronator   // Plochá noha (potřeba mediální podpory)
    }

    public enum VipLoyaltyTier
    {
        BronzeMember,
        SilverSprinter,
        GoldGrandPrix,
        BlackOlympicVIP
    }

    [Serializable]
    public class CustomInsoleProfile
    {
        public FootArchType detectedArch = FootArchType.NeutralEfficiency;
        public float peakForefootPressureKpa = 340.0f;
        public float contactTimeReductionMs = 4.2f;
        public bool isCustomInsolePrinted = false;
    }

    /// <summary>
    /// Master 3D Foot-Scan Orthotics, Trade-In Exchange, and VIP Black Card Loyalty Engine.
    /// Simulates plantar pressure mapping, custom 3D printed carbon insoles, and cashback tiers.
    /// </summary>
    public class FootScanAndVipLoyaltyManager : MonoBehaviour
    {
        public static FootScanAndVipLoyaltyManager Instance { get; private set; }

        [Header("3D Podiatry Foot-Scan & Insoles")]
        public CustomInsoleProfile insoleProfile = new CustomInsoleProfile();
        public int insolePrintCostCoins = 18000;

        [Header("VIP Loyalty Club Program")]
        public VipLoyaltyTier currentVipTier = VipLoyaltyTier.SilverSprinter;
        public int totalCareerSpentCoins = 65000;
        public float currentCashbackPercent = 10.0f; // Cashback refunded on purchases

        private void Awake()
        {
            if (Instance == null) Instance = this;
            UpdateVipTierStatus();
        }

        public void UpdateVipTierStatus()
        {
            if (totalCareerSpentCoins >= 150000)
            {
                currentVipTier = VipLoyaltyTier.BlackOlympicVIP;
                currentCashbackPercent = 15.0f;
            }
            else if (totalCareerSpentCoins >= 75000)
            {
                currentVipTier = VipLoyaltyTier.GoldGrandPrix;
                currentCashbackPercent = 10.0f;
            }
            else if (totalCareerSpentCoins >= 25000)
            {
                currentVipTier = VipLoyaltyTier.SilverSprinter;
                currentCashbackPercent = 5.0f;
            }
            else
            {
                currentVipTier = VipLoyaltyTier.BronzeMember;
                currentCashbackPercent = 0.0f;
            }
        }

        public bool ScanFootAndPrintCustomInsole(FootArchType archType)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerCoins < insolePrintCostCoins) return false;

            shop.playerCoins -= insolePrintCostCoins;
            totalCareerSpentCoins += insolePrintCostCoins;
            UpdateVipTierStatus();

            insoleProfile.detectedArch = archType;
            insoleProfile.isCustomInsolePrinted = true;
            insoleProfile.contactTimeReductionMs = (archType == FootArchType.NeutralEfficiency) ? 4.5f : 5.8f;

            Debug.Log($"[FootScanLab] 👣 3D Sken dokončen! Vytištěny karbonové vložky pro: {archType} (-{insoleProfile.contactTimeReductionMs:F1}ms contact time)!");
            return true;
        }

        public int TradeInOldEquipment(string oldItemId)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null) return 0;

            int tradeInValueCoins = 8000;
            shop.playerCoins += tradeInValueCoins;

            Debug.Log($"[TradeIn] 🔁 Vybavení '{oldItemId}' odevzdáno na protiúčet! Vyplaceno +{tradeInValueCoins:N0} mincí!");
            return tradeInValueCoins;
        }
    }
}
