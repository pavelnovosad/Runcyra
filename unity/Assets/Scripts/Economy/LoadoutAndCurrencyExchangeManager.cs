using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class AthleteGearLoadout
    {
        public string loadoutId;
        public string loadoutName; // "100m Sprint Gold", "Long Jump Plyo", "Wet Rain Armor"
        public string equippedSpikeId;
        public string equippedSuitId;
        public string equippedEyewearId;
        public string equippedWatchId;
        public SpikePinType pinType;
    }

    /// <summary>
    /// Master Multi-Discipline Gear Loadouts, Currency Exchange, and Nanotech Self-Healing Resin Engine.
    /// Manages 1-click preset switching for sprints/jumps/wet conditions, currency conversion, and gear durability.
    /// </summary>
    public class LoadoutAndCurrencyExchangeManager : MonoBehaviour
    {
        public static LoadoutAndCurrencyExchangeManager Instance { get; private set; }

        [Header("Gear Preset Loadouts")]
        public List<AthleteGearLoadout> savedLoadouts = new List<AthleteGearLoadout>();
        public int activeLoadoutIndex = 0;

        [Header("Currency Exchange Rates")]
        public float coinsPerGemRate = 250.0f; // 1 Gem = 250 Coins

        [Header("Self-Healing Nanotech Resin")]
        public bool isSelfHealingResinActive = true;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeDefaultLoadouts();
        }

        public void InitializeDefaultLoadouts()
        {
            savedLoadouts.Clear();

            savedLoadouts.Add(new AthleteGearLoadout {
                loadoutId = "loadout_sprint_100m",
                loadoutName = "⚡ 100m Sprint Olympic Gold",
                equippedSpikeId = "spikes_nike_maxfly_gold",
                equippedSuitId = "suit_czech_olympic",
                equippedEyewearId = "shades_oakley_kato",
                equippedWatchId = "watch_apple_ultra_sport",
                pinType = SpikePinType.Pyramid7mmStandard
            });

            savedLoadouts.Add(new AthleteGearLoadout {
                loadoutId = "loadout_wet_track",
                loadoutName = "🌧️ Mokrá trať Rain Shield",
                equippedSpikeId = "spikes_puma_tokyo_nitro",
                equippedSuitId = "suit_cyra_biokevlar",
                equippedEyewearId = "shades_carbon_hud",
                equippedWatchId = "watch_garmin_forerunner",
                pinType = SpikePinType.ChristmasTree9mmWetTrack
            });

            savedLoadouts.Add(new AthleteGearLoadout {
                loadoutId = "loadout_field_jumps",
                loadoutName = "🦘 Skoky & Plyometrie Pro",
                equippedSpikeId = "spikes_adidas_sp3_strung",
                equippedSuitId = "suit_jamaica_king",
                equippedEyewearId = "shades_oakley_kato",
                equippedWatchId = "watch_garmin_forerunner",
                pinType = SpikePinType.TungstenCarbidePro
            });
        }

        public void ApplyLoadout(int index)
        {
            if (index < 0 || index >= savedLoadouts.Count) return;

            activeLoadoutIndex = index;
            var loadout = savedLoadouts[index];

            var shop = ProEquipmentShopManager.Instance;
            if (shop != null)
            {
                if (!string.IsNullOrEmpty(loadout.equippedSpikeId)) shop.EquipItem(loadout.equippedSpikeId);
                if (!string.IsNullOrEmpty(loadout.equippedSuitId)) shop.EquipItem(loadout.equippedSuitId);
                if (!string.IsNullOrEmpty(loadout.equippedEyewearId)) shop.EquipItem(loadout.equippedEyewearId);
                if (!string.IsNullOrEmpty(loadout.equippedWatchId)) shop.EquipItem(loadout.equippedWatchId);
            }

            var tuning = SpikeTuningAndSponsorshipManager.Instance;
            if (tuning != null)
            {
                tuning.TuneSpikePins(loadout.pinType);
            }

            Debug.Log($"[LoadoutManager] 🎒 Aktivován závodní loadout: '{loadout.loadoutName}'!");
        }

        public bool ExchangeGemsForCoins(int gemsToExchange)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerGems < gemsToExchange) return false;

            shop.playerGems -= gemsToExchange;
            int coinsGained = (int)(gemsToExchange * coinsPerGemRate);
            shop.playerCoins += coinsGained;

            Debug.Log($"[CurrencyExchange] 💱 Směněno {gemsToExchange} diamantů za +{coinsGained:N0} mincí!");
            return true;
        }
    }
}
