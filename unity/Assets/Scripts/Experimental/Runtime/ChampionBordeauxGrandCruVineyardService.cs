using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Bordeaux Grand Cru Vineyard & Subterranean Cellar Service.
    /// Manages the champion's private 100-hectare Grand Cru wine estate in Saint-Émilion (Bordeaux):
    /// Subterranean granite barrel vaults, bespoke championship vintage bottling, 150,000 EC annual connoisseur dividends, and +60% Epicurean Prestige.
    /// </summary>
    public class ChampionBordeauxGrandCruVineyardService : MonoBehaviour
    {
        [System.Serializable]
        public struct VineyardEstateState
        {
            public string vineyardAppellation;   // "Château Cyra • Saint-Émilion Grand Cru"
            public int vineyardHectares;         // 100 hectares
            public float annualVintageDividendsEc;// 150,000 EC
            public float epicureanPrestigeBonusPct;// +60.0%
            public bool isSubterraneanVaultActive;
            public string vineyardManifest;
        }

        /// <summary>
        /// Pure static calculation of vineyard estate production and epicurean prestige.
        /// </summary>
        public static VineyardEstateState EvaluateVineyard(
            int vintageBarrelAgingYears,
            int careerOlympicGolds)
        {
            int aging = Mathf.Clamp(vintageBarrelAgingYears, 2, 10);
            float dividends = aging * 15000f + 50000f; // Up to 200,000 EC
            float prestige = Mathf.Clamp(35.0f + (aging * 2.5f) + (careerOlympicGolds * 4.0f), 35.0f, 60.0f);

            string manifest = $"CHÂTEAU CYRA (Saint-Émilion Grand Cru): {aging}-Year Oak Aging | Connoisseur Dividends: {dividends:N0} EC | Epicurean Prestige: +{prestige:F0}%";

            return new VineyardEstateState
            {
                vineyardAppellation = "Château Cyra • Saint-Émilion Grand Cru Classé",
                vineyardHectares = 100,
                annualVintageDividendsEc = dividends,
                epicureanPrestigeBonusPct = prestige,
                isSubterraneanVaultActive = true,
                vineyardManifest = manifest
            };
        }
    }
}
