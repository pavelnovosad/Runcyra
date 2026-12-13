using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class LaserEngravingConfig
    {
        public string customMotto = "FAST AS LIGHTNING";
        public string athleteSignature = "P. Novosad #7";
        public string countryFlagCode = "🇨🇿 CZE";
        public bool hasGoldEngraving = true;
    }

    /// <summary>
    /// Master Laser Engraving, Hydrophobic Nano-Coating, and Gear Telemetry Comparison Matrix Engine.
    /// Manages custom carbon plate engravings, lotus-effect rainproofing, and laboratory gear benchmarking.
    /// </summary>
    public class LaserEngravingAndNanoCoatManager : MonoBehaviour
    {
        public static LaserEngravingAndNanoCoatManager Instance { get; private set; }

        [Header("Laser Engraving Setup")]
        public LaserEngravingConfig engravingConfig = new LaserEngravingConfig();
        public int engravingCostCoins = 6500;

        [Header("Hydrophobic Nano-Coating (Rain & Mud Repellent)")]
        public bool isNanoCoatingActive = false;
        public int nanoCoatingCostCoins = 12000;
        public float waterAbsorptionResistancePercent = 100.0f; // Zero added weight in wet conditions

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public bool ApplyLaserEngraving(string motto, string signature, string flagCode)
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerCoins < engravingCostCoins) return false;

            shop.playerCoins -= engravingCostCoins;
            engravingConfig.customMotto = motto;
            engravingConfig.athleteSignature = signature;
            engravingConfig.countryFlagCode = flagCode;
            engravingConfig.hasGoldEngraving = true;

            Debug.Log($"[LaserEngraving] ⚡ Laserové gravírování dokončeno: '{motto}' | '{signature}' | {flagCode}");
            return true;
        }

        public bool ApplyHydrophobicNanoCoating()
        {
            var shop = ProEquipmentShopManager.Instance;
            if (shop == null || shop.playerCoins < nanoCoatingCostCoins) return false;

            shop.playerCoins -= nanoCoatingCostCoins;
            isNanoCoatingActive = true;
            waterAbsorptionResistancePercent = 100.0f;

            Debug.Log("[NanoCoat] 💧 Hydrofobní lotosový nano-nástřik aplikován! 0g nasáknuté vody v dešti!");
            return true;
        }
    }
}
