using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Apparel Brand & Signature Spike Incubator Service.
    /// Manages the athlete's personal global fashion & sports gear empire (like Air Jordan / CR7):
    /// Signature carbon sprint spikes, boutique fashion lines, signing junior ambassadors, and earning 120,000 EC/week in royalties.
    /// </summary>
    public class ChampionApparelBrandIncubatorService : MonoBehaviour
    {
        public enum BrandIncubationTier
        {
            CapsuleCollection,
            StandaloneLabel,
            GlobalAthleticsEmpire
        }

        [System.Serializable]
        public struct ApparelBrandState
        {
            public BrandIncubationTier brandTier;
            public string brandName;             // e.g. "CYRA SPEED CORP • SIGNATURE LINE"
            public int signedAmbassadorAthletes; // e.g. 12 junior prodigies
            public float weeklyMerchandiseRoyaltyEc;// 120,000 EC
            public float globalFashionPrestigePct;// +35%
            public string brandEmpireSummary;
        }

        /// <summary>
        /// Pure static calculation of apparel brand empire performance and royalties.
        /// </summary>
        public static ApparelBrandState EvaluateBrandEmpire(
            string name,
            int totalCareerGolds,
            int ambassadorCount)
        {
            BrandIncubationTier tier;
            float royalties;
            float prestige;

            if (totalCareerGolds >= 4)
            {
                tier = BrandIncubationTier.GlobalAthleticsEmpire;
                royalties = 120000.0f;
                prestige = 38.0f;
            }
            else if (totalCareerGolds >= 2)
            {
                tier = BrandIncubationTier.StandaloneLabel;
                royalties = 65000.0f;
                prestige = 22.0f;
            }
            else
            {
                tier = BrandIncubationTier.CapsuleCollection;
                royalties = 25000.0f;
                prestige = 10.0f;
            }

            string summary = $"APPAREL EMPIRE [{name}]: {tier} | {ambassadorCount} Ambassadors | Royalties: {royalties:N0} EC/week (Prestige +{prestige:F0}%)";

            return new ApparelBrandState
            {
                brandTier = tier,
                brandName = name,
                signedAmbassadorAthletes = ambassadorCount,
                weeklyMerchandiseRoyaltyEc = royalties,
                globalFashionPrestigePct = prestige,
                brandEmpireSummary = summary
            };
        }
    }
}
