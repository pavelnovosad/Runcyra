using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Global Luxury Estate & Residence Portfolio Service.
    /// Manages the champion's worldwide high-performance residences (Monaco Penthouse, Eugene Trackside Villa, Iten High-Altitude Lodge, Kingston Coastal Estate):
    /// Complete jet-lag acclimatization immunity in host continents and +45% Global Brand Influence.
    /// </summary>
    public class ChampionGlobalEstatePortfolioService : MonoBehaviour
    {
        public enum ChampionEstateProperty
        {
            Monaco_PortHercule_Penthouse,
            Eugene_Hayward_TracksideVilla,
            Iten_RiftValley_AltitudeLodge,
            Kingston_Norbrook_OceanEstate
        }

        [System.Serializable]
        public struct GlobalEstatePortfolioReport
        {
            public int totalPropertiesOwned;     // 1 to 4
            public float globalBrandInfluenceBonusPct;// +15% to +45%
            public bool hasContinentalAcclimationImmunity;
            public float totalPortfolioValuationEc;// 1,500,000 EC
            public string portfolioManifestReport;
        }

        /// <summary>
        /// Pure static calculation of global estate portfolio benefits and brand valuation.
        /// </summary>
        public static GlobalEstatePortfolioReport EvaluatePortfolio(
            int propertiesCount)
        {
            int count = Mathf.Clamp(propertiesCount, 1, 4);
            float influence = count * 11.25f; // up to +45%
            float valuation = count * 375000f; // up to 1,500,000 EC

            string report = $"ESTATE PORTFOLIO: {count} Global High-Performance Residences Owned | Brand Influence: +{influence:F1}% | Valuation: {valuation:N0} EC";

            return new GlobalEstatePortfolioReport
            {
                totalPropertiesOwned = count,
                globalBrandInfluenceBonusPct = influence,
                hasContinentalAcclimationImmunity = count >= 2,
                totalPortfolioValuationEc = valuation,
                portfolioManifestReport = report
            };
        }
    }
}
