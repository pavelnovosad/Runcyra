using System;
using UnityEngine;

namespace RunCyra.Economy
{
    /// <summary>
    /// AAA Dual-Currency Economy & Athlete Wealth Management Service.
    /// Manages Energy Credits (EC) and Diamond Gems (💎), sponsorship stipend payouts,
    /// dynamic purchase affordability validation, and VIP discount tiers.
    /// </summary>
    public class AthleticEconomyCurrencyService : MonoBehaviour
    {
        public enum CurrencyType
        {
            EnergyCredits,
            DiamondGems
        }

        public enum VipMembershipTier
        {
            Standard,
            ProAthlete,
            OlympicElite,
            DiamondLegend
        }

        [System.Serializable]
        public struct AthleteWallet
        {
            public long energyCreditsBalance;
            public int diamondGemsBalance;
            public VipMembershipTier vipTier;
            public float shopDiscountMultiplier; // e.g. 0.85 = 15% VIP discount
            public string walletSummary;
        }

        [System.Serializable]
        public struct TransactionResult
        {
            public bool isSuccess;
            public CurrencyType currencyUsed;
            public long amountDeducted;
            public long remainingCredits;
            public int remainingGems;
            public string message;
        }

        /// <summary>
        /// Pure static calculation of VIP discounts and wallet state.
        /// </summary>
        public static AthleteWallet CalculateWallet(
            long credits,
            int gems,
            VipMembershipTier tier)
        {
            float discount = tier switch
            {
                VipMembershipTier.DiamondLegend => 0.75f, // 25% discount
                VipMembershipTier.OlympicElite => 0.85f,  // 15% discount
                VipMembershipTier.ProAthlete => 0.92f,    // 8% discount
                _ => 1.00f
            };

            return new AthleteWallet
            {
                energyCreditsBalance = Math.Max(0L, credits),
                diamondGemsBalance = Mathf.Max(0, gems),
                vipTier = tier,
                shopDiscountMultiplier = discount,
                walletSummary = $"Wallet: {credits:N0} EC | 💎 {gems:N0} Gems | VIP: {tier} ({(1f - discount) * 100:F0}% Off)"
            };
        }

        /// <summary>
        /// Pure static transaction processing with VIP discount application.
        /// </summary>
        public static TransactionResult ProcessPurchase(
            ref AthleteWallet wallet,
            CurrencyType currency,
            long baseCost)
        {
            long finalCost = (long)Mathf.Round(baseCost * wallet.shopDiscountMultiplier);

            if (currency == CurrencyType.EnergyCredits)
            {
                if (wallet.energyCreditsBalance < finalCost)
                {
                    return new TransactionResult
                    {
                        isSuccess = false,
                        currencyUsed = currency,
                        amountDeducted = 0,
                        remainingCredits = wallet.energyCreditsBalance,
                        remainingGems = wallet.diamondGemsBalance,
                        message = $"Insufficient Energy Credits! Needed: {finalCost:N0}, Available: {wallet.energyCreditsBalance:N0}"
                    };
                }

                wallet.energyCreditsBalance -= finalCost;
            }
            else
            {
                if (wallet.diamondGemsBalance < finalCost)
                {
                    return new TransactionResult
                    {
                        isSuccess = false,
                        currencyUsed = currency,
                        amountDeducted = 0,
                        remainingCredits = wallet.energyCreditsBalance,
                        remainingGems = wallet.diamondGemsBalance,
                        message = $"Insufficient Diamond Gems! Needed: {finalCost:N0} 💎, Available: {wallet.diamondGemsBalance:N0} 💎"
                    };
                }

                wallet.diamondGemsBalance -= (int)finalCost;
            }

            return new TransactionResult
            {
                isSuccess = true,
                currencyUsed = currency,
                amountDeducted = finalCost,
                remainingCredits = wallet.energyCreditsBalance,
                remainingGems = wallet.diamondGemsBalance,
                message = $"Purchase Approved: -{finalCost:N0} {(currency == CurrencyType.EnergyCredits ? "EC" : "💎")}"
            };
        }
    }
}
