using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    /// <summary>
    /// AAA 3D Holo-Boutique Equipment Shop & Stat Comparison Engine.
    /// Catalog of luxury track spikes, aerodynamic suits, smart bio-sensors, and recovery gear
    /// with multi-tier rarity (Common, Rare, Epic, Legendary, Prototype) and performance modifiers.
    /// </summary>
    public class HoloBoutiqueShopService : MonoBehaviour
    {
        public enum GearCategory
        {
            SpikesFootwear,
            AeroSpeedsuit,
            CarbonRecoveryBoots,
            SmartWearableBiometrics,
            TitaniumEyewear
        }

        public enum ItemRarityTier
        {
            Common,
            Rare,
            Epic,
            Legendary,
            WorldRecordPrototype
        }

        [System.Serializable]
        public struct BoutiqueItem
        {
            public string itemId;
            public string displayName;
            public GearCategory category;
            public ItemRarityTier rarity;
            public long priceEnergyCredits;
            public int priceDiamondGems;
            public float topSpeedBonusPct;       // +0.5% to +4.5%
            public float accelerationBonusPct;   // +1.0% to +6.0%
            public float staminaDrainReductionPct;// -2.0% to -12.0%
            public float dragReductionPct;       // -1.0% to -5.5%
            public string modelPrefabId;
        }

        /// <summary>
        /// Pure static lookup and creation of boutique gear items.
        /// </summary>
        public static BoutiqueItem CreateBoutiqueItem(
            string id,
            string name,
            GearCategory category,
            ItemRarityTier rarity,
            long ecPrice,
            int gemPrice)
        {
            float speedBonus = 0f;
            float accelBonus = 0f;
            float staminaSave = 0f;
            float dragSave = 0f;

            switch (rarity)
            {
                case ItemRarityTier.WorldRecordPrototype:
                    speedBonus = 4.2f;
                    accelBonus = 5.8f;
                    staminaSave = 10.5f;
                    dragSave = 4.8f;
                    break;

                case ItemRarityTier.Legendary:
                    speedBonus = 3.0f;
                    accelBonus = 4.0f;
                    staminaSave = 7.5f;
                    dragSave = 3.2f;
                    break;

                case ItemRarityTier.Epic:
                    speedBonus = 2.0f;
                    accelBonus = 2.5f;
                    staminaSave = 5.0f;
                    dragSave = 2.0f;
                    break;

                case ItemRarityTier.Rare:
                    speedBonus = 1.0f;
                    accelBonus = 1.5f;
                    staminaSave = 2.5f;
                    break;

                case ItemRarityTier.Common:
                default:
                    speedBonus = 0.4f;
                    accelBonus = 0.5f;
                    break;
            }

            return new BoutiqueItem
            {
                itemId = id,
                displayName = name,
                category = category,
                rarity = rarity,
                priceEnergyCredits = ecPrice,
                priceDiamondGems = gemPrice,
                topSpeedBonusPct = speedBonus,
                accelerationBonusPct = accelBonus,
                staminaDrainReductionPct = staminaSave,
                dragReductionPct = dragSave,
                modelPrefabId = $"Prefab_Shop_{id}"
            };
        }
    }
}
