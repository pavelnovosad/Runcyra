using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Events;
using TMPro;

public class ShopAndLabUIManager : MonoBehaviour
{
    public enum ShopItemCategory { SpikesShoes, AeroSuitAndApparel, ThrowingImplement, VaultingPole, AccessoryAndChalk }

    public enum LabSkillType
    {
        BlockStartReflex,       // 1.1 Reflex startovních bloků (Rychlejší Drive Phase 0-25 m)
        StrideRhythmSweetSpot,  // 1.2 Rytmická synchronizace (Širší okno pro mačkání A/D)
        ChestDipBiomechanics,   // 1.3 Cílový předklon fotobuňka (+8 cm bez ztráty rychlosti)
        AtpCpCapacity,          // 2.1 Syntéza kreatinfosfátu (Prodloužení max sprintu ze 7 na 11 s)
        LactateBuffer,          // 2.2 Svalový laktátový pufr (Zpomalení tuhnutí na 400 m a 110 m př.)
        AerobicVo2Max,          // 2.3 Kyslíková kapacita VO2Max (1500 m tempo + obnova energie)
        AerodynamicReleaseGuide,// 3.1 Větrný tunel: Ideální úhel náběhu oštěpu/disku
        AnklePlyometricSnap,    // 3.2 Pružnost šlach kotníku (Odraz dálka/výška +3.5 %)
        TendonInjuryResistance  // 4.1 Kolagenová pevnost šlach (Odolnost proti ruptuře hamstringu)
    }

    [System.Serializable]
    public class ShopCatalogItem
    {
        public string itemId;
        public string title;
        [TextArea(2, 3)] public string description;
        public ShopItemCategory category;
        public int priceMoney;
        public bool isPurchased;
        public bool isEquipped;

        [Header("Statistické bonusy položky")]
        public float strideLengthBonusMeters = 0f;     // např. +0.09 m až +0.23 m pro tretry
        public float strideFrequencyBonusHz = 0f;      // např. +0.23 Hz
        public float poleEnergyEfficiencyBonus = 0f;   // např. +0.11 pro karbonovou tyč
        public float javelinLiftBonusMultiplier = 1.0f;// např. 1.08f až 1.14f pro oštěp
        public float fatigueReductionPercent = 0f;     // např. 15 % pro DryFit
        public float windResistanceBonusSpeed = 0f;    // např. +0.15 m/s pro AeroSpeedSuit
        public float injuryRiskReductionPercent = 0f;  // např. 40 % pro lýtkové návleky
        public float gyroscopicStabilityBonus = 0f;    // např. +25 % pro RimSpin disk
        public float rhythmWindowBonusMs = 0f;         // např. +15 ms pro brýle AeroVisor
        public bool antiSlipChalkEnabled = false;      // Protiskluzové magnézium v dešti

        [Header("Propojení s 3D modelem / Skinem na postavě")]
        public EquipmentItemSO equipmentAssetToEquip;  // Oblečení / tretry / doplňky
        public string equipmentSkinIdToApply;          // např. "CARBON_STEALTH" nebo "OLYMPIC_GOLD_WR"
    }

    [System.Serializable]
    public class LabResearchSkill
    {
        public LabSkillType skillType;
        public string skillName;
        [TextArea(2, 3)] public string scientificDescription;
        public int currentLevel = 0;
        public int maxLevel = 5;
        public int baseResearchPointCost = 100;
        public float bonusPerLevel = 0.05f; // +5 % za každou úroveň

        public int GetCurrentUpgradeCost() => baseResearchPointCost * (currentLevel + 1);
    }

    [Header("Měny hráče (zobrazované v horní liště 2D UI)")]
    public int playerMoney = 2500;          // Peníze ($) pro nákup vybavení v Obchodě
    public int playerResearchPoints = 300;  // Výzkumné body (RP) pro skilly v Laboratoři
    public int cryoChamberCostMoney = 500;  // Cena za okamžitou regeneraci v kryokomoře

    [Header("Textové prvky 2D UI")]
    public TMP_Text moneyText;
    public TMP_Text researchPointsText;
    public TMP_Text statusFeedbackText;

    [Header("Panely 2D UI (otevírají se při vstupu do Obchodu nebo Laboratoře)")]
    public GameObject shop2DUIPanel;
    public GameObject laboratory2DUIPanel;

    [Header("Databáze Obchodu a Laboratoře")]
    public List<ShopCatalogItem> shopItems = new List<ShopCatalogItem>();
    public List<LabResearchSkill> labSkills = new List<LabResearchSkill>();

    [Header("Reference na skripty atleta (automaticky přijímají zakoupené bonusy!)")]
    public RuntimeEquipmentSystem athleteEquipment;
    public AthleticEquipmentSkinManager skinManager;
    public AthleteBiomechanicsController athleteLocomotion;
    public PoleVaultPhysicsController poleVaultController;
    public AthleteCareerAndPeriodization careerAndFatigue;
    public BiomechanicalInjurySystem injurySystem;

    public UnityEvent onInventoryOrSkillsUpdated;

    private void Start()
    {
        InitializeDefaultCatalogIfEmpty();
        RefreshCurrencyUI();
    }

    /// <summary>
    /// Otevře nebo zavře 2D UI Obchodu / Laboratoře.
    /// </summary>
    public void OpenShopUI(bool open)
    {
        if (shop2DUIPanel != null) shop2DUIPanel.SetActive(open);
        if (open && laboratory2DUIPanel != null) laboratory2DUIPanel.SetActive(false);
        RefreshCurrencyUI();
    }

    public void OpenLaboratoryUI(bool open)
    {
        if (laboratory2DUIPanel != null) laboratory2DUIPanel.SetActive(open);
        if (open && shop2DUIPanel != null) shop2DUIPanel.SetActive(false);
        RefreshCurrencyUI();
    }

    /// <summary>
    /// Nákup nebo nasazení položky v 2D Atletickém Obchodě (zavolej z UI tlačítka položky).
    /// </summary>
    public void BuyOrEquipShopItem(string itemId)
    {
        ShopCatalogItem item = shopItems.Find(x => x.itemId == itemId);
        if (item == null) return;

        if (!item.isPurchased)
        {
            if (playerMoney < item.priceMoney)
            {
                ShowFeedback($"Nedostatek financí! Potřebuješ ${item.priceMoney:N0}.");
                return;
            }

            playerMoney -= item.priceMoney;
            item.isPurchased = true;
            ShowFeedback($"Zakoupeno vybavení: {item.title}!");
        }

        // Sundej předchozí položku ze stejné kategorie a nasaď novou
        foreach (var other in shopItems)
        {
            if (other.category == item.category)
                other.isEquipped = false;
        }
        item.isEquipped = true;

        // Pokud má položka 3D model oblečení/treter/doplňků, obleč ho na postavu
        if (item.equipmentAssetToEquip != null && athleteEquipment != null)
        {
            athleteEquipment.EquipItem(item.equipmentAssetToEquip);
        }

        RecalculateAllBonusesOnAthlete();
        RefreshCurrencyUI();
        onInventoryOrSkillsUpdated?.Invoke();
    }

    /// <summary>
    /// Vylepšení vědeckého skillu v 2D Sportovní Laboratoři (zavolej z UI tlačítka v laboratoři).
    /// </summary>
    public void UpgradeLabSkill(int skillEnumIndex)
    {
        LabSkillType type = (LabSkillType)skillEnumIndex;
        LabResearchSkill skill = labSkills.Find(s => s.skillType == type);
        if (skill == null) return;

        if (skill.currentLevel >= skill.maxLevel)
        {
            ShowFeedback($"Skill '{skill.skillName}' je již na maximální úrovni ({skill.maxLevel})!");
            return;
        }

        int cost = skill.GetCurrentUpgradeCost();
        if (playerResearchPoints < cost)
        {
            ShowFeedback($"Nedostatek výzkumných bodů! Potřebuješ {cost} RP.");
            return;
        }

        playerResearchPoints -= cost;
        skill.currentLevel++;

        ShowFeedback($"Laboratoř: '{skill.skillName}' vylepšen na Level {skill.currentLevel}!");
        RecalculateAllBonusesOnAthlete();
        RefreshCurrencyUI();
        onInventoryOrSkillsUpdated?.Invoke();
    }

    /// <summary>
    /// Speciální tlačítko v 2D UI Laboratoře: Kryokomora (-140 °C) a sportovní fyzioterapie.
    /// Okamžitě odstraní akutní únavu a vyléčí natažený hamstring / rameno.
    /// </summary>
    public void UseLabCryoChamberAndPhysio()
    {
        if (playerMoney < cryoChamberCostMoney)
        {
            ShowFeedback($"Kryokomora stojí ${cryoChamberCostMoney:N0}!");
            return;
        }

        playerMoney -= cryoChamberCostMoney;

        if (careerAndFatigue != null)
            careerAndFatigue.acuteFatigue = 0f;

        if (injurySystem != null)
            injurySystem.FullPhysiotherapyHeal();

        ShowFeedback("Kryokomora (-140 °C) dokončena! Únava je na 0 % a svaly jsou plně zregenerované.");
        RefreshCurrencyUI();
    }

    /// <summary>
    /// Sečte všechny bonusy ze zakoupeného vybavení v Obchodě a skillů v Laboratoři
    /// a přímo je zapíše do pohybového a fyzikálního systému atleta.
    /// </summary>
    public void RecalculateAllBonusesOnAthlete()
    {
        float totalStrideLenBonus = 0f;
        float totalStrideFreqBonus = 0f;
        float totalPoleEffBonus = 0f;
        float totalInjuryResistance = 0f;

        foreach (var item in shopItems)
        {
            if (item.isEquipped)
            {
                totalStrideLenBonus += item.strideLengthBonusMeters;
                totalStrideFreqBonus += item.strideFrequencyBonusHz;
                totalPoleEffBonus += item.poleEnergyEfficiencyBonus;
                totalInjuryResistance += item.injuryRiskReductionPercent;
            }
        }

        // Bonusy ze skillů v Laboratoři
        float atpBonusLevels = GetSkillLevel(LabSkillType.AtpCpCapacity);
        float rhythmBonusLevels = GetSkillLevel(LabSkillType.StrideRhythmSweetSpot);
        float tendonLevels = GetSkillLevel(LabSkillType.TendonInjuryResistance);
        totalInjuryResistance += (tendonLevels * 18f);

        if (athleteLocomotion != null)
        {
            athleteLocomotion.maxStrideLengthMeters = 2.25f + totalStrideLenBonus + (rhythmBonusLevels * 0.02f);
            athleteLocomotion.maxStrideFrequencyHz = 4.65f + totalStrideFreqBonus + (atpBonusLevels * 0.04f);
        }

        if (poleVaultController != null)
        {
            poleVaultController.energyConversionEfficiency = 1.15f + totalPoleEffBonus;
        }

        if (injurySystem != null)
        {
            // Vyšší odolnost snižuje penalizaci hamstringu
            float resistNorm = Mathf.Clamp01(totalInjuryResistance / 100f);
            injurySystem.hamstringStridePenalty = Mathf.Lerp(0.08f, 0.03f, resistNorm);
        }
    }

    public int GetSkillLevel(LabSkillType type)
    {
        LabResearchSkill s = labSkills.Find(x => x.skillType == type);
        return s != null ? s.currentLevel : 0;
    }

    /// <summary>
    /// Přidá hráči odměnu po skončení závodu nebo za překonání rekordu.
    /// </summary>
    public void AwardPrizeMoneyAndResearch(int moneyEarned, int researchPointsEarned)
    {
        playerMoney += moneyEarned;
        playerResearchPoints += researchPointsEarned;
        RefreshCurrencyUI();
    }

    public void RefreshCurrencyUI()
    {
        if (moneyText != null) moneyText.text = $"${playerMoney:N0}";
        if (researchPointsText != null) researchPointsText.text = $"{playerResearchPoints} RP";
    }

    private void ShowFeedback(string message)
    {
        if (statusFeedbackText != null)
            statusFeedbackText.text = message;
        Debug.Log($"[Shop & Lab UI] {message}");
    }

    public void InitializeDefaultCatalogIfEmpty()
    {
        if (shopItems.Count == 0)
        {
            // 1. Tretry (Spikes)
            shopItems.Add(new ShopCatalogItem
            {
                itemId = "SPIKES_CLUB",
                title = "Klubové tartanové tretry",
                description = "Základní přilnavost na tartanu, standardní odraz.",
                category = ShopItemCategory.SpikesShoes,
                priceMoney = 0,
                isPurchased = true,
                isEquipped = true
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "SPIKES_NITROPLATE",
                title = "Karbonové tretry NitroPlate 7mm",
                description = "+4 % k délce kroku (maxStrideLengthMeters), menší ztráta energie při odrazu.",
                category = ShopItemCategory.SpikesShoes,
                priceMoney = 1500,
                strideLengthBonusMeters = 0.09f
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "SPIKES_AIR_CARBON",
                title = "Bionické tretry Air-Carbon Pro",
                description = "+7 % k délce kroku, +3 % k odrazu v dálce/výšce + aktivuje Carbon Stealth skin s ocelovými hřeby.",
                category = ShopItemCategory.SpikesShoes,
                priceMoney = 6000,
                strideLengthBonusMeters = 0.16f,
                equipmentSkinIdToApply = "CARBON_STEALTH"
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "SPIKES_GOLD_WR",
                title = "Zlaté tretry WR 9.58 Edition",
                description = "+10 % k délce kroku, +5 % k maximální frekvenci + zlatý 24K skin treter.",
                category = ShopItemCategory.SpikesShoes,
                priceMoney = 20000,
                strideLengthBonusMeters = 0.23f,
                strideFrequencyBonusHz = 0.23f,
                equipmentSkinIdToApply = "OLYMPIC_GOLD_WR"
            });

            // 2. Dresy & Aero (Apparel)
            shopItems.Add(new ShopCatalogItem
            {
                itemId = "SUIT_DRYFIT",
                title = "Kompresní triko a šortky DryFit",
                description = "-15 % k akumulaci únavy při bězích na 400 m a 1500 m.",
                category = ShopItemCategory.AeroSuitAndApparel,
                priceMoney = 800,
                fatigueReductionPercent = 15f
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "SUIT_AEROSPEED",
                title = "Jednodílná kombinéza AeroSpeedSuit",
                description = "Odemyká 3D kombinézu Suit_AeroSpeedSuit_Pro, snižuje odpor vzduchu při sprintu (+0.15 m/s).",
                category = ShopItemCategory.AeroSuitAndApparel,
                priceMoney = 4500,
                windResistanceBonusSpeed = 0.15f
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "ACC_CALF_SLEEVES",
                title = "Kompresní návleky na lýtka + Tejpy",
                description = "Odemyká Accessory_CalfSleeves, snižuje riziko natažení hamstringu o 40 %.",
                category = ShopItemCategory.AeroSuitAndApparel,
                priceMoney = 1200,
                injuryRiskReductionPercent = 40f
            });

            // 3. Oštěpy & Disky (Throwing implements)
            shopItems.Add(new ShopCatalogItem
            {
                itemId = "JAVELIN_CLUB",
                title = "Duralový oštěp Club 800g",
                description = "Základní aerodynamika a tuhost, mírné kmitání po odhodu.",
                category = ShopItemCategory.ThrowingImplement,
                priceMoney = 0,
                isPurchased = true,
                isEquipped = true
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "JAVELIN_AERO_X",
                title = "Karbon-kevlarový oštěp AeroJavelin X",
                description = "+8 % aerodynamický vztlak (Cl), stabilnější let v protivětru (dolet +4 až 6 m).",
                category = ShopItemCategory.ThrowingImplement,
                priceMoney = 5000,
                javelinLiftBonusMultiplier = 1.08f
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "JAVELIN_VALKYRIE",
                title = "Zlatý oštěp Valkyrie 98m",
                description = "+14 % vztlak, širší ideální úhel náběhu alfa + Olympic Gold skin oštěpu.",
                category = ShopItemCategory.ThrowingImplement,
                priceMoney = 18000,
                javelinLiftBonusMultiplier = 1.14f,
                equipmentSkinIdToApply = "OLYMPIC_GOLD_WR"
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "DISCUS_RIMSPIN",
                title = "Mosazný obvodový disk RimSpin 2kg",
                description = "Vyšší moment setrvačnosti v ráfku -> +25 % gyroskopická stabilita a delší plachtění.",
                category = ShopItemCategory.ThrowingImplement,
                priceMoney = 4200,
                gyroscopicStabilityBonus = 0.25f
            });

            // 4. Skokanské tyče (Vaulting poles)
            shopItems.Add(new ShopCatalogItem
            {
                itemId = "POLE_FLEXGLASS",
                title = "Sklolaminátová tyč FlexGlass 4.90m",
                description = "Základní návratnost energie pružnosti (energyConversionEfficiency = 1.15).",
                category = ShopItemCategory.VaultingPole,
                priceMoney = 0,
                isPurchased = true,
                isEquipped = true,
                poleEnergyEfficiencyBonus = 0f
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "POLE_CATAPULT",
                title = "Karbon-epoxidová tyč Catapult 5.20m",
                description = "Zvyšuje návratnost energie ohybu na 1.26 (umožňuje skákat přes 6.00 m!).",
                category = ShopItemCategory.VaultingPole,
                priceMoney = 7500,
                poleEnergyEfficiencyBonus = 0.11f,
                equipmentSkinIdToApply = "CARBON_STEALTH"
            });

            // 5. Doplňky & Křída (Accessories & Consumables)
            shopItems.Add(new ShopCatalogItem
            {
                itemId = "ACC_AERO_VISOR",
                title = "Iridiové brýle AeroVisor + Čelenka",
                description = "Odemyká 3D brýle Accessory_Sunglasses_Aero a čelenku, rozšiřuje rytmické okno kroku o +15 ms.",
                category = ShopItemCategory.AccessoryAndChalk,
                priceMoney = 950,
                rhythmWindowBonusMs = 15f
            });

            shopItems.Add(new ShopCatalogItem
            {
                itemId = "CHALK_LIQUID_PRO",
                title = "Prémiové magnézium & Tekutá křída",
                description = "Zabraňuje vyklouznutí oštěpu/koule/tyče i v silném dešti (rainIntensity).",
                category = ShopItemCategory.AccessoryAndChalk,
                priceMoney = 300,
                antiSlipChalkEnabled = true
            });
        }

        if (labSkills.Count == 0)
        {
            // 1. Neuromuskulární impuls
            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.BlockStartReflex,
                skillName = "Reflex startovních bloků",
                scientificDescription = "Zkracuje prodlevu na výstřel a dává +12 % zrychlení v prvních 25 m (Drive Phase).",
                maxLevel = 5,
                baseResearchPointCost = 80
            });

            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.StrideRhythmSweetSpot,
                skillName = "Rytmická synchronizace (Sweet-Spot)",
                scientificDescription = "Rozšiřuje časové okno pro střídání kláves A / D o +10 % na úroveň (snazší udržet maximální kadenci).",
                maxLevel = 5,
                baseResearchPointCost = 100
            });

            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.ChestDipBiomechanics,
                skillName = "Biomechanika Chest Dip (Fotobuňka)",
                scientificDescription = "Cílový předklon hrudníkem posune těžiště na čáře o +8 cm dál bez ztráty rychlosti.",
                maxLevel = 3,
                baseResearchPointCost = 120
            });

            // 2. Energetický metabolismus
            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.AtpCpCapacity,
                skillName = "Syntéza kreatinfosfátu (ATP-CP)",
                scientificDescription = "Prodlužuje trvání maximálního bezkyslíkatého sprintu ze 7 sekund až na 11 sekund.",
                maxLevel = 5,
                baseResearchPointCost = 120
            });

            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.LactateBuffer,
                skillName = "Laktátový pufr (Karnozin)",
                scientificDescription = "Zpomaluje tuhnutí nohou (lactateLevel) v cílové rovince na 400 m a 110 m překážek o 35 %.",
                maxLevel = 5,
                baseResearchPointCost = 140
            });

            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.AerobicVo2Max,
                skillName = "Kyslíková kapacita VO2Max",
                scientificDescription = "Zvyšuje tempo na 1500 m a mezi disciplínami desetiboje automaticky obnoví +25 % energie navíc.",
                maxLevel = 5,
                baseResearchPointCost = 110
            });

            // 3. Aerodynamika & Balistika
            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.AerodynamicReleaseGuide,
                skillName = "Větrný tunel: Úhel náběhu (alfa)",
                scientificDescription = "V UI při hodu oštěpem/diskem zobrazuje živý ideální koridor úhlu odhodu s ohledem na aktuální vítr.",
                maxLevel = 5,
                baseResearchPointCost = 130
            });

            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.AnklePlyometricSnap,
                skillName = "Pružnost šlach kotníku (Plyometrie)",
                scientificDescription = "Při odrazu z prkna v dálce/trojskoku a výšce přidává +3.5 % vertikální a horizontální rychlosti.",
                maxLevel = 5,
                baseResearchPointCost = 150
            });

            // 4. Bio-regenerace & Šlachy
            labSkills.Add(new LabResearchSkill
            {
                skillType = LabSkillType.TendonInjuryResistance,
                skillName = "Kolagenová pevnost šlach",
                scientificDescription = "Snižuje pravděpodobnost zranění zadního stehna (hamstringu) a ramene o 18 % za každou úroveň.",
                maxLevel = 5,
                baseResearchPointCost = 160
            });
        }
    }
}
