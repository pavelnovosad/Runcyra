using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using RunCyra.Career;

namespace RunCyra.Modular
{
    /// <summary>
    /// Clash-of-Clans style in-game Shop & Equipment Controller.
    /// Allows browsing, purchasing with in-game currency, and equipping 3D kits, running shoes,
    /// discipline-specific spikes, and legendary aura items with live 3D character feedback.
    /// </summary>
    public class AthleteShopUIController : MonoBehaviour
    {
        public enum ShopCategoryTab
        {
            All,
            Kits,
            RunningShoes,
            DisciplineSpikes,
            DisciplineGear,      // Disky, Oštěpy, Koule, Tyče, Startovní bloky, Překážky
            LegendarySpecial
        }

        [Header("References")]
        public Transform athleteTransform;
        public WorldGameState gameState;

        [Header("State")]
        public ShopCategoryTab currentTab = ShopCategoryTab.All;
        public string selectedItemId = "";

        private void Start()
        {
            if (athleteTransform == null)
            {
                var athlete = GameObject.Find("Athlete_Player") ?? GameObject.Find("Athlete") ?? GameObject.FindWithTag("Player");
                if (athlete != null) athleteTransform = athlete.transform;
            }
        }

        /// <summary>
        /// Gets all items filtered by current shop tab.
        /// </summary>
        public List<EquipmentStatService.EquipmentItem> GetFilteredItems()
        {
            var result = new List<EquipmentStatService.EquipmentItem>();
            var catalog = EquipmentStatService.Catalog;

            foreach (var item in catalog)
            {
                bool match = false;
                switch (currentTab)
                {
                    case ShopCategoryTab.Kits:
                        match = item.category == "Kit";
                        break;
                    case ShopCategoryTab.RunningShoes:
                        match = item.category == "TrainingShoe";
                        break;
                    case ShopCategoryTab.DisciplineSpikes:
                        match = item.category == "Spikes";
                        break;
                    case ShopCategoryTab.DisciplineGear:
                        match = item.category == "Implements" || item.category == "Blocks" || item.category == "Hurdles";
                        break;
                    case ShopCategoryTab.LegendarySpecial:
                        match = item.rarity == "legendary" || item.rarity == "championship";
                        break;
                    case ShopCategoryTab.All:
                    default:
                        match = item.category == "Kit" || item.category == "TrainingShoe" || item.category == "Spikes" || item.category == "Implements" || item.category == "Blocks" || item.category == "Hurdles";
                        break;
                }
                if (match) result.Add(item);
            }
            return result;
        }

        /// <summary>
        /// Checks if player owns this item in inventory.
        /// </summary>
        public bool IsItemOwned(string itemId, WorldGameState state)
        {
            if (state == null || state.inventory == null) return false;
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && (entry.itemId == itemId || entry.itemId == "item_equipped_" + itemId))
                {
                    return true;
                }
            }
            return false;
        }

        /// <summary>
        /// Checks if item is currently equipped.
        /// </summary>
        public bool IsItemEquipped(string itemId, WorldGameState state)
        {
            if (state == null || state.inventory == null) return false;
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId == "item_equipped_" + itemId)
                {
                    return true;
                }
            }
            return state.runnerKitKey == itemId;
        }

        /// <summary>
        /// Purchases an item from shop, deducting coins and adding to inventory.
        /// </summary>
        public bool BuyItem(string itemId, WorldGameState state)
        {
            if (state == null) return false;
            var item = EquipmentStatService.FindById(itemId);
            if (item == null) return false;

            if (IsItemOwned(itemId, state))
            {
                Debug.Log($"[Shop] Item {item.displayName} is already owned!");
                return false;
            }

            if (state.coins < item.cost)
            {
                Debug.LogWarning($"[Shop] Insufficient coins! Required: {item.cost}, Available: {state.coins}");
                return false;
            }

            state.coins -= item.cost;
            if (state.inventory == null) state.inventory = new List<WorldInventoryEntry>();
            state.inventory.Add(new WorldInventoryEntry { itemId = itemId, quantity = 1 });

            Debug.Log($"[Shop] Successfully purchased {item.displayName} ({item.rarity.ToUpper()}) for {item.cost} coins!");
            return true;
        }

        /// <summary>
        /// Equips a purchased item onto the athlete in real time.
        /// </summary>
        public bool EquipItem(string itemId, WorldGameState state)
        {
            if (state == null) return false;
            var item = EquipmentStatService.FindById(itemId);
            if (item == null) return false;

            if (!IsItemOwned(itemId, state) && item.cost > 0)
            {
                Debug.LogWarning($"[Shop] Cannot equip unowned item {item.displayName}! Buy it first.");
                return false;
            }

            if (state.inventory == null) state.inventory = new List<WorldInventoryEntry>();

            // Unequip existing items of the same category
            for (int i = state.inventory.Count - 1; i >= 0; i--)
            {
                var entry = state.inventory[i];
                if (entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    string existingId = entry.itemId.Substring("item_equipped_".Length);
                    var existingItem = EquipmentStatService.FindById(existingId);
                    if (existingItem != null && existingItem.category == item.category)
                    {
                        entry.itemId = existingId; // back to unequipped
                    }
                }
            }

            // Set new item as equipped
            bool found = false;
            foreach (var entry in state.inventory)
            {
                if (entry.itemId == itemId)
                {
                    entry.itemId = "item_equipped_" + itemId;
                    found = true;
                    break;
                }
            }
            if (!found)
            {
                state.inventory.Add(new WorldInventoryEntry { itemId = "item_equipped_" + itemId, quantity = 1 });
            }

            if (item.category == "Kit")
            {
                state.runnerKitKey = itemId;
            }

            // Instantly apply appearance and visual effects to athlete
            if (athleteTransform != null)
            {
                WorldRuntimeEnhancer.ApplyAthleteAppearance(athleteTransform, state);
            }

            Debug.Log($"[Shop] Equipped {item.displayName} on athlete! Live stats & 3D mesh updated.");
            return true;
        }
    }
}
