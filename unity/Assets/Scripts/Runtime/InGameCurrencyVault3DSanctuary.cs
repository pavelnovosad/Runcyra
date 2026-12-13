using System;
using UnityEngine;

namespace RunCyra.World
{
    /// <summary>
    /// AAA In-Game 3D Currency Vault & Trophy Sanctum.
    /// Manages the physical 3D Treasury Vault and Champion's Trophy Sanctum within the Unity game world:
    /// 3D stacks of physical gold bullion bars, diamond gem prisms, Olympic gold medal showcases, and treasury balance ledgers.
    /// </summary>
    public class InGameCurrencyVault3DSanctuary : MonoBehaviour
    {
        [System.Serializable]
        public struct VaultSanctuaryState
        {
            public int goldCoinsBalance;         // e.g. 150,000
            public int diamondGemsBalance;       // e.g. 450
            public int seasonTokensCount;        // e.g. 1,200
            public int totalTrophiesDisplayed;   // e.g. 14
            public float vaultPrestigeMultiplier;// e.g. 2.5x
            public bool isSanctuaryActiveInWorld;
            public string vaultBalanceReport;
        }

        [Header("3D Vault References")]
        public Transform goldBullionStackRoot;
        public Transform floatingDiamondGem;
        public float gemLevitateSpeed = 2.5f;

        private void Update()
        {
            if (floatingDiamondGem != null)
            {
                float newY = Mathf.Sin(Time.time * gemLevitateSpeed) * 0.2f;
                floatingDiamondGem.localPosition = new Vector3(0f, newY, 0f);
                floatingDiamondGem.Rotate(0f, 40f * Time.deltaTime, 0f, Space.Self);
            }
        }

        /// <summary>
        /// Pure static calculation of 3D Vault and Trophy Sanctum state.
        /// </summary>
        public static VaultSanctuaryState EvaluateVaultSanctuary(
            int gold = 150000,
            int gems = 450,
            int tokens = 1200,
            int trophies = 14)
        {
            float mult = 1.0f + (trophies * 0.10f) + (gems * 0.002f);
            string report = $"3D TREASURY VAULT: Gold: {gold:N0} | Gems: {gems:N0} | Tokens: {tokens:N0} | Trophies: {trophies} (Prestige Mult: {mult:F2}x) [3D VAULT ACTIVE]";

            return new VaultSanctuaryState
            {
                goldCoinsBalance = gold,
                diamondGemsBalance = gems,
                seasonTokensCount = tokens,
                totalTrophiesDisplayed = trophies,
                vaultPrestigeMultiplier = mult,
                isSanctuaryActiveInWorld = true,
                vaultBalanceReport = report
            };
        }
    }
}
