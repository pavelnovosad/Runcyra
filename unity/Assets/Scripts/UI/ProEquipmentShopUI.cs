using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using RunCyra.Economy;

namespace RunCyra.UI
{
    public enum ShopNavigationSubTab
    {
        GearCatalog,         // 🛍️ Katalog vybavení
        BrandSponsorships,   // ✍️ Sponzorské smlouvy
        SpikeTuningStation,  // 🔧 Ladění & Ostření hrotů
        CustomKitDesigner    // 🎨 Vlastní editor dresů
    }

    /// <summary>
    /// Master Next-Gen Pro Equipment Shop UI Controller.
    /// Manages 7 gear departments, brand sponsorships (Nike, Puma, Adidas),
    /// spike pin tuning, custom uniform designer, and daily flash market deals.
    /// </summary>
    public class ProEquipmentShopUI : MonoBehaviour
    {
        [Header("Main Navigation Sub-Tabs")]
        public ShopNavigationSubTab currentSubTab = ShopNavigationSubTab.GearCatalog;
        public Button btnSubTabCatalog;
        public Button btnSubTabSponsorships;
        public Button btnSubTabSpikeTuning;
        public Button btnSubTabCustomKit;

        [Header("Gear Category Tabs")]
        public EquipmentCategory activeCategory = EquipmentCategory.SprintSpikes;
        public Button btnTabSpikes;
        public Button btnTabSuits;
        public Button btnTabEyewear;
        public Button btnTabWatches;
        public Button btnTabRecovery;
        public Button btnTabFieldGear;
        public Button btnTabCosmetics;

        [Header("Player Wallet Headers")]
        public Text txtPlayerCoins;
        public Text txtPlayerGems;
        public Text txtFlashDealTimer;

        [Header("Selected Item Inspect Showcase")]
        public GameObject itemInspectPanel;
        public Text txtInspectTitle;
        public Text txtInspectBrandRarity;
        public Text txtInspectDescription;
        public Text txtInspectStatBonuses;
        public Button btnPurchaseCoins;
        public Text txtPurchaseCoinsCost;
        public Button btnPurchaseGems;
        public Text txtPurchaseGemsCost;
        public Button btnEquipItem;
        public Text txtEquipButtonLabel;

        [Header("Sponsorships Panel")]
        public GameObject sponsorshipsPanelRoot;
        public Button btnSignNike;
        public Button btnSignPuma;
        public Button btnSignAdidas;
        public Text txtActiveSponsorStatus;

        [Header("Spike Tuning Station Panel")]
        public GameObject spikeTuningPanelRoot;
        public Text txtCurrentPinTypeLabel;
        public Text txtPinSharpnessPercent;
        public Button btnSelectPyramid7mm;
        public Button btnSelectTree9mm;
        public Button btnSelectCeramic6mm;
        public Button btnSelectTungstenPro;
        public Button btnSharpenPins;

        [Header("Custom Kit Designer Panel")]
        public GameObject customKitPanelRoot;
        public InputField inputBibNumber;
        public InputField inputNameTag;
        public Button btnApplyKitDesign;

        [Header("3D Pedestal Preview")]
        public Transform item3dPedestalRoot;
        public float pedestalRotationSpeed = 35.0f;

        private string _currentlySelectedItemId = "";

        private void Start()
        {
            SetupTabButtons();
            RefreshShopView();
        }

        private void SetupTabButtons()
        {
            // Sub-tabs
            if (btnSubTabCatalog != null) btnSubTabCatalog.onClick.AddListener(() => SwitchSubTab(ShopNavigationSubTab.GearCatalog));
            if (btnSubTabSponsorships != null) btnSubTabSponsorships.onClick.AddListener(() => SwitchSubTab(ShopNavigationSubTab.BrandSponsorships));
            if (btnSubTabSpikeTuning != null) btnSubTabSpikeTuning.onClick.AddListener(() => SwitchSubTab(ShopNavigationSubTab.SpikeTuningStation));
            if (btnSubTabCustomKit != null) btnSubTabCustomKit.onClick.AddListener(() => SwitchSubTab(ShopNavigationSubTab.CustomKitDesigner));

            // Categories
            if (btnTabSpikes != null) btnTabSpikes.onClick.AddListener(() => SwitchCategory(EquipmentCategory.SprintSpikes));
            if (btnTabSuits != null) btnTabSuits.onClick.AddListener(() => SwitchCategory(EquipmentCategory.AerodynamicRaceKit));
            if (btnTabEyewear != null) btnTabEyewear.onClick.AddListener(() => SwitchCategory(EquipmentCategory.PerformanceEyewear));
            if (btnTabWatches != null) btnTabWatches.onClick.AddListener(() => SwitchCategory(EquipmentCategory.SmartTelemetryWatch));
            if (btnTabRecovery != null) btnTabRecovery.onClick.AddListener(() => SwitchCategory(EquipmentCategory.RecoveryApparatus));
            if (btnTabFieldGear != null) btnTabFieldGear.onClick.AddListener(() => SwitchCategory(EquipmentCategory.FieldApparatusGear));
            if (btnTabCosmetics != null) btnTabCosmetics.onClick.AddListener(() => SwitchCategory(EquipmentCategory.CosmeticsVictoryFX));

            if (btnPurchaseCoins != null) btnPurchaseCoins.onClick.AddListener(() => OnPurchaseClicked(false));
            if (btnPurchaseGems != null) btnPurchaseGems.onClick.AddListener(() => OnPurchaseClicked(true));
            if (btnEquipItem != null) btnEquipItem.onClick.AddListener(OnEquipClicked);

            // Sponsorship buttons
            if (btnSignNike != null) btnSignNike.onClick.AddListener(() => SignSponsor("nike_pro"));
            if (btnSignPuma != null) btnSignPuma.onClick.AddListener(() => SignSponsor("puma_fastr"));
            if (btnSignAdidas != null) btnSignAdidas.onClick.AddListener(() => SignSponsor("adidas_adizero"));

            // Spike Tuning buttons
            if (btnSelectPyramid7mm != null) btnSelectPyramid7mm.onClick.AddListener(() => TunePins(SpikePinType.Pyramid7mmStandard));
            if (btnSelectTree9mm != null) btnSelectTree9mm.onClick.AddListener(() => TunePins(SpikePinType.ChristmasTree9mmWetTrack));
            if (btnSelectCeramic6mm != null) btnSelectCeramic6mm.onClick.AddListener(() => TunePins(SpikePinType.Ceramic6mmDryTrack));
            if (btnSelectTungstenPro != null) btnSelectTungstenPro.onClick.AddListener(() => TunePins(SpikePinType.TungstenCarbidePro));
            if (btnSharpenPins != null) btnSharpenPins.onClick.AddListener(SharpenCurrentPins);

            // Custom kit
            if (btnApplyKitDesign != null) btnApplyKitDesign.onClick.AddListener(ApplyCustomKit);
        }

        private void Update()
        {
            if (item3dPedestalRoot != null)
            {
                item3dPedestalRoot.Rotate(Vector3.up, pedestalRotationSpeed * Time.deltaTime, Space.World);
            }

            var tuningMgr = SpikeTuningAndSponsorshipManager.Instance;
            if (tuningMgr != null && txtFlashDealTimer != null)
            {
                int hours = (int)(tuningMgr.dailyRotationTimer / 3600f);
                int mins = (int)((tuningMgr.dailyRotationTimer % 3600f) / 60f);
                int secs = (int)(tuningMgr.dailyRotationTimer % 60f);
                txtFlashDealTimer.text = $"🔥 FLASH SLEVY: {hours:D2}:{mins:D2}:{secs:D2}";
            }
        }

        public void SwitchSubTab(ShopNavigationSubTab subTab)
        {
            currentSubTab = subTab;

            if (itemInspectPanel != null) itemInspectPanel.SetActive(subTab == ShopNavigationSubTab.GearCatalog);
            if (sponsorshipsPanelRoot != null) sponsorshipsPanelRoot.SetActive(subTab == ShopNavigationSubTab.BrandSponsorships);
            if (spikeTuningPanelRoot != null) spikeTuningPanelRoot.SetActive(subTab == ShopNavigationSubTab.SpikeTuningStation);
            if (customKitPanelRoot != null) customKitPanelRoot.SetActive(subTab == ShopNavigationSubTab.CustomKitDesigner);

            RefreshShopView();
        }

        public void SwitchCategory(EquipmentCategory category)
        {
            activeCategory = category;
            SwitchSubTab(ShopNavigationSubTab.GearCatalog);
        }

        public void RefreshShopView()
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null) return;

            if (txtPlayerCoins != null) txtPlayerCoins.text = $"🪙 {shop.playerCoins:N0}";
            if (txtPlayerGems != null) txtPlayerGems.text = $"💎 {shop.playerGems:N0}";

            var tuningMgr = SpikeTuningAndSponsorshipManager.Instance;
            if (tuningMgr != null)
            {
                if (txtActiveSponsorStatus != null)
                {
                    var signed = tuningMgr.sponsorships.Find(x => x.isSigned);
                    txtActiveSponsorStatus.text = signed != null ? $"Smlouva: {signed.brandName} (Sleva {signed.brandDiscountPercent}%)" : "Žádný sponzor";
                }
                if (txtCurrentPinTypeLabel != null) txtCurrentPinTypeLabel.text = $"Hroty: {tuningMgr.currentPinType}";
                if (txtPinSharpnessPercent != null) txtPinSharpnessPercent.text = $"Ostrost: {tuningMgr.pinSharpnessPercent:F0}%";
            }

            var categoryItems = shop.GetItemsByCategory(activeCategory);
            if (categoryItems.Count > 0 && string.IsNullOrEmpty(_currentlySelectedItemId))
            {
                SelectItemForInspection(categoryItems[0].itemId);
            }
        }

        public void SelectItemForInspection(string itemId)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null) return;

            var item = shop.catalog.Find(x => x.itemId == itemId);
            if (item == null) return;

            _currentlySelectedItemId = itemId;

            if (itemInspectPanel != null) itemInspectPanel.SetActive(true);
            if (txtInspectTitle != null) txtInspectTitle.text = $"{item.iconEmoji} {item.displayName.ToUpper()}";
            if (txtInspectBrandRarity != null)
            {
                txtInspectBrandRarity.text = $"[ {item.brandName.ToUpper()} | {item.rarity.ToString().ToUpper()} ]";
                txtInspectBrandRarity.color = GetRarityColor(item.rarity);
            }
            if (txtInspectDescription != null) txtInspectDescription.text = item.description;

            string stats = "";
            if (item.topSpeedMultiplier > 1.0f) stats += $"▲ +{(item.topSpeedMultiplier - 1.0f) * 100f:F1}% Maximální rychlost\n";
            if (item.reactionLatencyReductionMs > 0.0f) stats += $"▲ -{item.reactionLatencyReductionMs:F0} ms Reakční zkrácení\n";
            if (item.aerodynamicDragReductionPercent > 0.0f) stats += $"▲ +{item.aerodynamicDragReductionPercent:F1}% Aerodynamická efektivita\n";
            if (item.elasticEnergyReturnBonusPercent > 0.0f) stats += $"▲ +{item.elasticEnergyReturnBonusPercent:F1}% Elastická návratnost šlach\n";
            if (item.fatigueRecoveryBonusPercent > 0.0f) stats += $"▲ +{item.fatigueRecoveryBonusPercent:F0}% Rychlejší regenerace únavy\n";
            if (item.fieldDistanceBonusMeters > 0.0f) stats += $"▲ +{item.fieldDistanceBonusMeters:F2} m Bonus k disciplíně\n";

            if (txtInspectStatBonuses != null) txtInspectStatBonuses.text = string.IsNullOrEmpty(stats) ? "Kosmetický doplněk" : stats.Trim();

            if (item.isUnlocked)
            {
                if (btnPurchaseCoins != null) btnPurchaseCoins.gameObject.SetActive(false);
                if (btnPurchaseGems != null) btnPurchaseGems.gameObject.SetActive(false);
                if (btnEquipItem != null)
                {
                    btnEquipItem.gameObject.SetActive(true);
                    if (txtEquipButtonLabel != null) txtEquipButtonLabel.text = item.isEquipped ? "✓ NASAZENO" : "NASADIT VYBAVENÍ";
                    btnEquipItem.interactable = !item.isEquipped;
                }
            }
            else
            {
                if (btnEquipItem != null) btnEquipItem.gameObject.SetActive(false);
                if (btnPurchaseCoins != null)
                {
                    btnPurchaseCoins.gameObject.SetActive(true);
                    if (txtPurchaseCoinsCost != null) txtPurchaseCoinsCost.text = $"🪙 {item.priceCoins:N0}";
                    btnPurchaseCoins.interactable = shop.playerCoins >= item.priceCoins;
                }
                if (btnPurchaseGems != null)
                {
                    btnPurchaseGems.gameObject.SetActive(true);
                    if (txtPurchaseGemsCost != null) txtPurchaseGemsCost.text = $"💎 {item.priceGems}";
                    btnPurchaseGems.interactable = shop.playerGems >= item.priceGems;
                }
            }
        }

        public void OnPurchaseClicked(bool useGems)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || string.IsNullOrEmpty(_currentlySelectedItemId)) return;

            bool success = shop.PurchaseItem(_currentlySelectedItemId, useGems);
            if (success)
            {
                shop.EquipItem(_currentlySelectedItemId);
                RefreshShopView();
                SelectItemForInspection(_currentlySelectedItemId);
            }
        }

        public void OnEquipClicked()
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || string.IsNullOrEmpty(_currentlySelectedItemId)) return;

            shop.EquipItem(_currentlySelectedItemId);
            RefreshShopView();
            SelectItemForInspection(_currentlySelectedItemId);
        }

        public void SignSponsor(string sponsorId)
        {
            var tuningMgr = SpikeTuningAndSponsorshipManager.Instance;
            if (tuningMgr != null)
            {
                tuningMgr.SignSponsorshipContract(sponsorId);
                RefreshShopView();
            }
        }

        public void TunePins(SpikePinType pinType)
        {
            var tuningMgr = SpikeTuningAndSponsorshipManager.Instance;
            if (tuningMgr != null)
            {
                tuningMgr.TuneSpikePins(pinType);
                RefreshShopView();
            }
        }

        public void SharpenCurrentPins()
        {
            var tuningMgr = SpikeTuningAndSponsorshipManager.Instance;
            if (tuningMgr != null)
            {
                tuningMgr.pinSharpnessPercent = 100.0f;
                RefreshShopView();
                Debug.Log("[SpikeTuning] 💎 Hroty přebroušeny na diamantovém brusu na 100%!");
            }
        }

        public void ApplyCustomKit()
        {
            var tuningMgr = SpikeTuningAndSponsorshipManager.Instance;
            if (tuningMgr == null) return;

            int bib = 7;
            if (inputBibNumber != null && int.TryParse(inputBibNumber.text, out int parsedBib)) bib = parsedBib;
            string name = (inputNameTag != null && !string.IsNullOrEmpty(inputNameTag.text)) ? inputNameTag.text.ToUpper() : "NOVOSAD";

            tuningMgr.UpdateCustomKit(new Color(0.85f, 0.15f, 0.2f), new Color(0.1f, 0.3f, 0.85f), bib, name);
        }

        private Color GetRarityColor(ItemRarity rarity)
        {
            switch (rarity)
            {
                case ItemRarity.Common: return Color.white;
                case ItemRarity.Rare: return new Color(0.2f, 0.75f, 1.0f);
                case ItemRarity.Epic: return new Color(0.85f, 0.35f, 1.0f);
                case ItemRarity.Legendary: return new Color(1.0f, 0.85f, 0.15f);
                default: return Color.white;
            }
        }
    }
}
