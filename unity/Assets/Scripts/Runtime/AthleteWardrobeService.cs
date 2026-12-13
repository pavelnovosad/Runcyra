using System;
using System.Collections.Generic;

namespace RunCyra.Career
{
    /// <summary>
    /// Šatník atleta — čistá logika nad <see cref="WorldGameState"/>.
    ///
    /// Model: atlet je jedno tělo (kůže) a oblečení jsou vyměnitelné meshe.
    /// Každý slot (Dres, Trenýrky, Ponožky, Boty, Návleky) je výhradní — obléknutí
    /// nového kusu automaticky svlékne předchozí, takže na atletovi nikdy nejsou
    /// dva dresy zároveň.
    ///
    /// Vlastnictví i oblečení se ukládají do inventáře stavu hry:
    ///   item_owned_&lt;id&gt;     … koupeno
    ///   item_equipped_&lt;id&gt;  … právě na sobě
    /// (stejný formát, jaký už používá zbytek ekonomiky).
    /// </summary>
    public static class AthleteWardrobeService
    {
        public const string OwnedPrefix = "item_owned_";
        public const string EquippedPrefix = "item_equipped_";

        /// <summary>Startovní výbava — hráč ji má od první minuty zdarma.</summary>
        public static readonly string[] StarterLoadout =
        {
            "singlet_chalk", "shorts_chalk", "socks_white", "shoe_club",
        };

        public sealed class SetStatus
        {
            public string id;
            public string displayName;
            public int worn;
            public int required;
            public bool complete;
        }

        public sealed class PurchaseResult
        {
            public bool success;
            public string error = "";
            public int coinsLeft;
        }

        // ── katalog ──────────────────────────────────────────────────────────
        public static List<EquipmentStatService.EquipmentItem> ItemsForSlot(string slot)
        {
            var result = new List<EquipmentStatService.EquipmentItem>();
            foreach (var item in EquipmentStatService.Catalog)
            {
                if (item.IsWardrobe && string.Equals(item.slot, slot, StringComparison.OrdinalIgnoreCase))
                    result.Add(item);
            }
            return result;
        }

        public static EquipmentStatService.EquipmentItem Find(string itemId)
        {
            var item = EquipmentStatService.FindById(itemId);
            return item != null && item.IsWardrobe ? item : null;
        }

        // ── stav ─────────────────────────────────────────────────────────────
        public static bool Owns(WorldGameState state, string itemId)
        {
            return Quantity(state, OwnedPrefix + itemId) > 0 || IsStarter(itemId);
        }

        public static bool IsEquipped(WorldGameState state, string itemId)
        {
            return Quantity(state, EquippedPrefix + itemId) > 0;
        }

        public static bool IsStarter(string itemId)
        {
            foreach (var id in StarterLoadout)
                if (id == itemId) return true;
            return false;
        }

        /// <summary>Slot → id oblečené položky (jen sloty, které něco mají).</summary>
        public static Dictionary<string, string> EquippedBySlot(WorldGameState state)
        {
            var result = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            if (state?.inventory == null) return result;
            foreach (var entry in state.inventory)
            {
                if (entry == null || entry.quantity <= 0 || entry.itemId == null) continue;
                if (!entry.itemId.StartsWith(EquippedPrefix, StringComparison.OrdinalIgnoreCase)) continue;
                var item = Find(entry.itemId.Substring(EquippedPrefix.Length));
                if (item == null) continue;
                // Při kolizi vyhrává dražší kus — stav se tím sám opraví.
                if (result.TryGetValue(item.slot, out var current))
                {
                    var currentItem = Find(current);
                    if (currentItem != null && currentItem.cost >= item.cost) continue;
                }
                result[item.slot] = item.id;
            }
            return result;
        }

        /// <summary>Doplní chybějící sloty startovní výbavou (nikdy nahý atlet).</summary>
        public static Dictionary<string, string> ResolveLoadout(WorldGameState state)
        {
            var worn = EquippedBySlot(state);
            foreach (var id in StarterLoadout)
            {
                var item = Find(id);
                if (item != null && !worn.ContainsKey(item.slot)) worn[item.slot] = item.id;
            }
            return worn;
        }

        // ── nákup a oblékání ─────────────────────────────────────────────────
        /// <summary>Nejnižší podíl katalogové ceny, který obchod smí naúčtovat.
        /// Chrání ekonomiku, kdyby klient poslal nesmyslně nízkou částku.</summary>
        public const double MinDiscountedShare = 0.5;

        /// <summary>Cena, kterou opravdu strhneme.</summary>
        /// <param name="offered">Cena nabídnutá obchodem (sleva dne, komplet).
        /// Nula znamená „bez slevy". Nikdy nepřeplatíme nad katalogovou cenu
        /// a nikdy nesletíme pod <see cref="MinDiscountedShare"/>.</param>
        public static int EffectivePrice(EquipmentStatService.EquipmentItem item, int offered)
        {
            if (item == null) return 0;
            if (offered <= 0 || offered >= item.cost) return item.cost;
            // Čistá logika bez závislosti na UnityEngine — tenhle soubor
            // se testuje i mimo běžící hru.
            int floorPrice = (int)Math.Ceiling(item.cost * MinDiscountedShare);
            return offered > floorPrice ? offered : floorPrice;
        }

        public static PurchaseResult Purchase(WorldGameState state, string itemId, int offeredPrice = 0)
        {
            var result = new PurchaseResult { coinsLeft = state?.coins ?? 0 };
            var item = Find(itemId);
            if (state == null || item == null)
            {
                result.error = "Položka neexistuje.";
                return result;
            }
            if (Owns(state, itemId))
            {
                result.error = "Tuhle věc už vlastníš.";
                return result;
            }
            if (state.prestige < item.unlockPrestige)
            {
                result.error = $"Potřebuješ prestiž {item.unlockPrestige}.";
                return result;
            }
            int price = EffectivePrice(item, offeredPrice);
            if (state.coins < price)
            {
                result.error = $"Chybí ti {price - state.coins} mincí.";
                return result;
            }

            state.coins -= price;
            SetQuantity(state, OwnedPrefix + itemId, 1);
            result.success = true;
            result.coinsLeft = state.coins;
            return result;
        }

        /// <summary>Obleče položku a svlékne, co měl atlet ve stejném slotu.</summary>
        public static bool Equip(WorldGameState state, string itemId)
        {
            var item = Find(itemId);
            if (state == null || item == null || !Owns(state, itemId)) return false;

            foreach (var other in ItemsForSlot(item.slot))
            {
                if (other.id != itemId) SetQuantity(state, EquippedPrefix + other.id, 0);
            }
            SetQuantity(state, EquippedPrefix + itemId, 1);
            return true;
        }

        public static bool Unequip(WorldGameState state, string itemId)
        {
            if (state == null || Find(itemId) == null) return false;
            SetQuantity(state, EquippedPrefix + itemId, 0);
            return true;
        }

        /// <summary>Seznam (meshKey, textureKey) pro vykreslení — předává se rigu.</summary>
        public static List<KeyValuePair<string, string>> BuildRenderLoadout(WorldGameState state)
        {
            var result = new List<KeyValuePair<string, string>>();
            var worn = ResolveLoadout(state);
            // Pořadí kreslení: nejdřív spodní vrstvy, pak svrchní.
            foreach (var slot in AthleteWardrobeCatalog.Slots)
            {
                if (!worn.TryGetValue(slot, out var itemId)) continue;
                var item = Find(itemId);
                if (item == null || string.IsNullOrEmpty(item.meshKey)) continue;
                result.Add(new KeyValuePair<string, string>(item.meshKey, item.textureKey));
            }
            return result;
        }

        // ── setové bonusy ────────────────────────────────────────────────────
        public static List<SetStatus> SetProgress(WorldGameState state)
        {
            var worn = new HashSet<string>(ResolveLoadout(state).Values);
            var result = new List<SetStatus>();
            foreach (var set in AthleteWardrobeCatalog.Sets)
            {
                int count = 0;
                foreach (var item in EquipmentStatService.Catalog)
                    if (item.setId == set.id && worn.Contains(item.id)) count++;
                if (count == 0) continue;
                result.Add(new SetStatus
                {
                    id = set.id,
                    displayName = set.displayName,
                    worn = count,
                    required = set.requiredPieces,
                    complete = count >= set.requiredPieces,
                });
            }
            return result;
        }

        // ── inventář ─────────────────────────────────────────────────────────
        private static int Quantity(WorldGameState state, string key)
        {
            if (state?.inventory == null) return 0;
            foreach (var entry in state.inventory)
                if (entry != null && string.Equals(entry.itemId, key, StringComparison.OrdinalIgnoreCase))
                    return entry.quantity;
            return 0;
        }

        private static void SetQuantity(WorldGameState state, string key, int quantity)
        {
            if (state == null) return;
            state.inventory ??= new List<WorldInventoryEntry>();
            foreach (var entry in state.inventory)
            {
                if (entry != null && string.Equals(entry.itemId, key, StringComparison.OrdinalIgnoreCase))
                {
                    entry.quantity = quantity;
                    return;
                }
            }
            if (quantity > 0)
                state.inventory.Add(new WorldInventoryEntry { itemId = key, quantity = quantity });
        }
    }
}
