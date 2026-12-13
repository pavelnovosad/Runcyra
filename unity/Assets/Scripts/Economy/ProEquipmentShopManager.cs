using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Economy
{
    public enum EquipmentCategory
    {
        SprintSpikes,          // 👟 Závodní tretry & Karbonové pláty
        AerodynamicRaceKit,    // 🎽 Aerodynamické kombinézy & Dresy
        PerformanceEyewear,    // 🕶️ Aerodynamické brýle
        SmartTelemetryWatch,   // ⌚ Chytré hodinky & Senzory
        RecoveryApparatus,     // 🔋 Regenerace & Kryoterapie
        FieldApparatusGear,    // 🪓 Vybavení pro vrhy, tyč a oštěp
        CosmeticsVictoryFX     // 🎨 Vítězné aury, stopa plamenů, oslavy
    }

    public enum ItemRarity
    {
        Common,    // Standardní bílá
        Rare,      // Modrá
        Epic,      // Fialová
        Legendary  // Zlatá s animovanou aurou
    }

    [Serializable]
    public class ProShopItem
    {
        public string itemId;
        public string displayName;
        public string brandName; // "Nike", "Puma", "Adidas", "Asics", "Oakley", "Garmin", "RunCyra Pro"
        public string iconEmoji;
        public EquipmentCategory category;
        public ItemRarity rarity;
        public int priceCoins;
        public int priceGems;
        public bool isUnlocked;
        public bool isEquipped;

        [Header("3D Model & Visuals")]
        public string fbxModelPath;
        public Color accentColor = Color.white;

        [Header("Stat Boosts")]
        public float topSpeedMultiplier = 1.0f; // e.g. 1.035 (+3.5% top speed)
        public float reactionLatencyReductionMs = 0.0f; // e.g. -10ms
        public float aerodynamicDragReductionPercent = 0.0f; // e.g. -5.2%
        public float elasticEnergyReturnBonusPercent = 0.0f; // e.g. +6.5%
        public float fatigueRecoveryBonusPercent = 0.0f; // e.g. +25%
        public float fieldDistanceBonusMeters = 0.0f; // e.g. +4.5m for javelin/discus

        [TextArea]
        public string description;
    }

    /// <summary>
    /// Master 25+ Item Pro Equipment Shop & Economy Manager.
    /// Manages 7 specialized sports departments, item rarity tiers,
    /// real-time stat delta evaluations, and gear equipping across 3D athletes.
    /// </summary>
    public class ProEquipmentShopManager : MonoBehaviour
    {
        public static ProEquipmentShopManager Instance { get; private set; }

        [Header("Player Wallet")]
        public int playerCoins = 85000;
        public int playerGems = 350;

        [Header("Shop Catalog")]
        public List<ProShopItem> catalog = new List<ProShopItem>();

        private void Awake()
        {
            if (Instance == null) Instance = this;
            InitializeComprehensiveCatalog();
        }

        public void InitializeComprehensiveCatalog()
        {
            catalog.Clear();

            // =========================================================================
            // 1. 👟 ZÁVODNÍ TRETRY & KARBONOVÉ PLÁTY (Sprint Spikes)
            // =========================================================================
            catalog.Add(new ProShopItem {
                itemId = "spikes_nike_maxfly_gold", displayName = "Nike Air Zoom Maxfly 2 (Olympic Gold)", brandName = "Nike",
                iconEmoji = "👟", category = EquipmentCategory.SprintSpikes, rarity = ItemRarity.Legendary,
                priceCoins = 25000, priceGems = 50, isUnlocked = true, isEquipped = true,
                fbxModelPath = "Assets/Resources/Models/Shoe_Gold.fbx", accentColor = new Color(1.0f, 0.85f, 0.2f),
                topSpeedMultiplier = 1.032f, reactionLatencyReductionMs = 8.0f, elasticEnergyReturnBonusPercent = 6.5f,
                description = "Vzduchové polštáře Zoom Air v přední části s karbonovým plátem Flyplate pro maximální katapultový odraz."
            });

            catalog.Add(new ProShopItem {
                itemId = "spikes_puma_tokyo_nitro", displayName = "Puma evoSPEED Tokyo Nitro", brandName = "Puma",
                iconEmoji = "👟", category = EquipmentCategory.SprintSpikes, rarity = ItemRarity.Epic,
                priceCoins = 18000, priceGems = 35, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/Shoe_Neon.fbx", accentColor = new Color(0.2f, 1.0f, 0.4f),
                topSpeedMultiplier = 1.028f, reactionLatencyReductionMs = 6.0f, elasticEnergyReturnBonusPercent = 5.0f,
                description = "Ultralehká pěna Nitro Elite napuštěná dusíkem pro bleskovou odezvu v plné rychlosti."
            });

            catalog.Add(new ProShopItem {
                itemId = "spikes_adidas_sp3_strung", displayName = "Adidas Adizero Prime SP3 Strung", brandName = "Adidas",
                iconEmoji = "👟", category = EquipmentCategory.SprintSpikes, rarity = ItemRarity.Legendary,
                priceCoins = 32000, priceGems = 75, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/Shoe_Gold.fbx", accentColor = new Color(0.2f, 0.85f, 1.0f),
                topSpeedMultiplier = 1.040f, reactionLatencyReductionMs = 11.0f, elasticEnergyReturnBonusPercent = 8.2f,
                description = "Roboticky vyplétaný bezešvý svršek Strung a karbonové energetické tyče EnergyRods."
            });

            catalog.Add(new ProShopItem {
                itemId = "spikes_cyra_zerog", displayName = "RunCyra Cyber-Spike Zero-G", brandName = "RunCyra Pro",
                iconEmoji = "⚡👟", category = EquipmentCategory.SprintSpikes, rarity = ItemRarity.Legendary,
                priceCoins = 60000, priceGems = 150, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/Shoe_Cyber_ZeroG.fbx", accentColor = new Color(1.0f, 0.2f, 0.8f),
                topSpeedMultiplier = 1.055f, reactionLatencyReductionMs = 15.0f, elasticEnergyReturnBonusPercent = 12.0f,
                description = "Futuristický prototyp s elektromagnetickým odpružením a nulovou ztrátou deformační energie."
            });

            // =========================================================================
            // 2. 🎽 AERODYNAMICKÉ KOMBINÉZY (Aerodynamic Speed Suits)
            // =========================================================================
            catalog.Add(new ProShopItem {
                itemId = "suit_czech_olympic", displayName = "Czech National Olympic Speedsuit", brandName = "Czech Olympic Team",
                iconEmoji = "🎽", category = EquipmentCategory.AerodynamicRaceKit, rarity = ItemRarity.Epic,
                priceCoins = 12000, priceGems = 20, isUnlocked = true, isEquipped = true,
                fbxModelPath = "Assets/Resources/Models/AthleteBody_Clothed.fbx", accentColor = new Color(0.9f, 0.15f, 0.2f),
                aerodynamicDragReductionPercent = 4.2f,
                description = "Oficiální česká národní olympijská kombinéza s aerodynamickými mikrodrážkami na pažích a stehnech."
            });

            catalog.Add(new ProShopItem {
                itemId = "suit_jamaica_king", displayName = "Jamaica Sprint King Gold Suit", brandName = "Puma / JAM",
                iconEmoji = "🎽", category = EquipmentCategory.AerodynamicRaceKit, rarity = ItemRarity.Legendary,
                priceCoins = 28000, priceGems = 60, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/AthleteBody_Clothed.fbx", accentColor = new Color(1.0f, 0.85f, 0.1f),
                aerodynamicDragReductionPercent = 6.0f, topSpeedMultiplier = 1.015f,
                description = "Legendární zlato-černo-zelená kombinéza inspirovaná světovým rekordem Usaina Bolta."
            });

            catalog.Add(new ProShopItem {
                itemId = "suit_cyra_biokevlar", displayName = "RunCyra Bio-Kevlar Exosuit", brandName = "RunCyra Pro",
                iconEmoji = "🛡️🎽", category = EquipmentCategory.AerodynamicRaceKit, rarity = ItemRarity.Legendary,
                priceCoins = 50000, priceGems = 120, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/AthleteBody_Clothed.fbx", accentColor = new Color(0.2f, 0.9f, 1.0f),
                aerodynamicDragReductionPercent = 8.5f, topSpeedMultiplier = 1.025f,
                description = "Nanovláknový biokevlarový oblek s aktivním usměrňováním mezní vrstvy proudícího vzduchu."
            });

            // =========================================================================
            // 3. 🕶️ SPORTOVNÍ BRÝLE (Performance Eyewear)
            // =========================================================================
            catalog.Add(new ProShopItem {
                itemId = "shades_oakley_kato", displayName = "Oakley Kato Olympic Prism Gold", brandName = "Oakley",
                iconEmoji = "🕶️", category = EquipmentCategory.PerformanceEyewear, rarity = ItemRarity.Epic,
                priceCoins = 9500, priceGems = 25, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/Eyewear_Kato_Prism.fbx", accentColor = new Color(1.0f, 0.8f, 0.2f),
                aerodynamicDragReductionPercent = 1.8f,
                description = "Bezobroučkový anatomický štít přiléhající přímo k nosu pro nulové víření vzduchu kolem očí."
            });

            catalog.Add(new ProShopItem {
                itemId = "shades_carbon_hud", displayName = "Carbon Cyber-Shades AR HUD", brandName = "RunCyra Pro",
                iconEmoji = "🕶️⚡", category = EquipmentCategory.PerformanceEyewear, rarity = ItemRarity.Legendary,
                priceCoins = 22000, priceGems = 55, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/Sunglasses_Carbon.fbx", accentColor = new Color(0.2f, 0.85f, 1.0f),
                aerodynamicDragReductionPercent = 2.5f, reactionLatencyReductionMs = 5.0f,
                description = "Brýle s integrovaným laserovým displejem promítajícím virtuální linii světového rekordu přímo na dráhu."
            });

            // =========================================================================
            // 4. ⌚ CHYTRÉ HODINKY & BIOMETRIE (Smartwatches)
            // =========================================================================
            catalog.Add(new ProShopItem {
                itemId = "watch_garmin_forerunner", displayName = "Garmin Forerunner 965 Olympic", brandName = "Garmin",
                iconEmoji = "⌚", category = EquipmentCategory.SmartTelemetryWatch, rarity = ItemRarity.Epic,
                priceCoins = 14000, priceGems = 30, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/SmartWatch.fbx", accentColor = new Color(0.2f, 0.9f, 0.4f),
                fatigueRecoveryBonusPercent = 10.0f,
                description = "Živá telemetrie kadence kroků, doby kontaktu se zemí a laktátového prahu."
            });

            catalog.Add(new ProShopItem {
                itemId = "watch_apple_ultra_sport", displayName = "Apple Watch Ultra Titanium Pro", brandName = "Apple",
                iconEmoji = "⌚", category = EquipmentCategory.SmartTelemetryWatch, rarity = ItemRarity.Legendary,
                priceCoins = 26000, priceGems = 65, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/SmartWatch_Titanium_Ultra.fbx", accentColor = new Color(1.0f, 0.5f, 0.1f),
                fatigueRecoveryBonusPercent = 18.0f,
                description = "Titanové pouzdro s duální GPS a přesným EKG senzorem srdeční variability (HRV)."
            });

            // =========================================================================
            // 5. 🔋 REGENERACE & KRYOTERAPIE (Recovery Apparatus)
            // =========================================================================
            catalog.Add(new ProShopItem {
                itemId = "rec_normatec_boots", displayName = "Hyperice Normatec 3 Compression Boots", brandName = "Hyperice",
                iconEmoji = "🔋", category = EquipmentCategory.RecoveryApparatus, rarity = ItemRarity.Epic,
                priceCoins = 16000, priceGems = 40, isUnlocked = false, isEquipped = false,
                fatigueRecoveryBonusPercent = 25.0f,
                description = "Pneumatické kompresní návleky urychlující odplavení laktátu ze stehen a lýtek po rozbězích."
            });

            catalog.Add(new ProShopItem {
                itemId = "rec_cryo_arctic", displayName = "Cryo-Chamber Arctic -140°C", brandName = "CryoLab",
                iconEmoji = "❄️🔋", category = EquipmentCategory.RecoveryApparatus, rarity = ItemRarity.Legendary,
                priceCoins = 45000, priceGems = 100, isUnlocked = false, isEquipped = false,
                fatigueRecoveryBonusPercent = 50.0f,
                description = "Celotělová kryokomora s kapalným dusíkem pro okamžitou 100% regeneraci svalového tonusu."
            });

            // =========================================================================
            // 6. 🪓 NÁČINÍ PRO TECHNICKÉ DISCIPLÍNY (Field Apparatus)
            // =========================================================================
            catalog.Add(new ProShopItem {
                itemId = "gear_javelin_nordic_800g", displayName = "Nordic Sport Champion Carbon Javelin 800g", brandName = "Nordic Sport",
                iconEmoji = "🎯", category = EquipmentCategory.FieldApparatusGear, rarity = ItemRarity.Legendary,
                priceCoins = 24000, priceGems = 55, isUnlocked = false, isEquipped = false,
                fbxModelPath = "Assets/Resources/Models/Javelin_Nordic_Carbon800g.fbx",
                fieldDistanceBonusMeters = 5.2f,
                description = "Karbonový oštěp s maximální tuhostí těla pro házení za hranici 95 metrů."
            });

            catalog.Add(new ProShopItem {
                itemId = "gear_pole_ucs_spirit", displayName = "UCS Spirit Carbon Pole 5.20m", brandName = "UCS Spirit",
                iconEmoji = "🎪", category = EquipmentCategory.FieldApparatusGear, rarity = ItemRarity.Legendary,
                priceCoins = 28000, priceGems = 65, isUnlocked = false, isEquipped = false,
                fieldDistanceBonusMeters = 0.22f, // +22cm bar height
                description = "Tyč z lehkých uhlíkových vláken s bleskovým rozvinutím energie v bodu obratu."
            });

            // =========================================================================
            // 7. 🎨 VÍTĚZNÉ EFEKTY & AURY (Cosmetics Victory FX)
            // =========================================================================
            catalog.Add(new ProShopItem {
                itemId = "fx_gold_flame_trail", displayName = "Zlatá stopa plamenů za tretrami", brandName = "VFX Pro",
                iconEmoji = "🔥👟", category = EquipmentCategory.CosmeticsVictoryFX, rarity = ItemRarity.Legendary,
                priceCoins = 35000, priceGems = 90, isUnlocked = false, isEquipped = false,
                description = "Při překročení rychlosti 11.5 m/s vyšlehují z hrotů treter zlaté plameny na tartanu."
            });

            catalog.Add(new ProShopItem {
                itemId = "fx_lightning_bolt_aura", displayName = "Blesková aura vítěze na stupních", brandName = "VFX Pro",
                iconEmoji = "⚡👑", category = EquipmentCategory.CosmeticsVictoryFX, rarity = ItemRarity.Legendary,
                priceCoins = 40000, priceGems = 110, isUnlocked = false, isEquipped = false,
                description = "Elektrické blesky a světelná laserová show při dekorování zlatou medailí."
            });
        }

        public bool PurchaseItem(string itemId, bool useGems = false)
        {
            var item = catalog.Find(x => x.itemId == itemId);
            if (item == null || item.isUnlocked) return false;

            if (useGems)
            {
                if (playerGems >= item.priceGems)
                {
                    playerGems -= item.priceGems;
                    item.isUnlocked = true;
                    Debug.Log($"[ProShop] 💎 Koupeno '{item.displayName}' za {item.priceGems} diamantů!");
                    return true;
                }
            }
            else
            {
                if (playerCoins >= item.priceCoins)
                {
                    playerCoins -= item.priceCoins;
                    item.isUnlocked = true;
                    Debug.Log($"[ProShop] 🪙 Koupeno '{item.displayName}' za {item.priceCoins:N0} mincí!");
                    return true;
                }
            }

            return false;
        }

        public bool EquipItem(string itemId)
        {
            var item = catalog.Find(x => x.itemId == itemId);
            if (item == null || !item.isUnlocked) return false;

            // Unequip all items in same category
            foreach (var other in catalog)
            {
                if (other.category == item.category)
                {
                    other.isEquipped = false;
                }
            }

            item.isEquipped = true;
            Debug.Log($"[ProShop] 👟 Nasazeno: '{item.displayName}'!");
            return true;
        }

        public List<ProShopItem> GetItemsByCategory(EquipmentCategory category)
        {
            return catalog.FindAll(x => x.category == category);
        }
    }
}
