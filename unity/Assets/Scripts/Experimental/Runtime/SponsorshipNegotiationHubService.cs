using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Sponsorship Negotiation & Brand Deals Hub.
    /// Simulates multi-tiered contract negotiations with global sports brands (Nike, Puma, Adidas, Red Bull, Maurten),
    /// signing bonuses, performance milestone clauses, brand loyalty progression, and prototype gear unlocks.
    /// </summary>
    public class SponsorshipNegotiationHubService : MonoBehaviour
    {
        public enum SponsorBrand
        {
            ApexAero,          // Top tier sprint apparel & spike tech
            VortexEnergy,      // Energy drink & high-speed adrenaline partner
            HydroMaurten,      // Hydrogel sports fuel & endurance nutrition
            TitaniumSpikeCo,   // Bespoke carbon hardware manufacturer
            GlobalAthletics    // General apparel & footwear giant
        }

        [System.Serializable]
        public struct SponsorContractOffer
        {
            public SponsorBrand brand;
            public string brandDisplayName;
            public int signingBonusDollars;
            public int winBonusDollars;
            public int worldRecordBonusDollars;
            public int requiredPrestigeLevel;
            public string milestoneObjective;      // e.g. "Run sub-9.90s 2x in official meets"
            public string exclusiveGearUnlockName; // e.g. "Vortex Carbon Wing Spikes"
            public int contractDurationSeasons;
        }

        /// <summary>
        /// Pure static generator of brand contract offers based on athlete prestige and career status.
        /// </summary>
        public static SponsorContractOffer GenerateContract(SponsorBrand brand, float athletePrestige)
        {
            float p = Mathf.Clamp(athletePrestige, 0f, 100f);

            return brand switch
            {
                SponsorBrand.VortexEnergy => new SponsorContractOffer
                {
                    brand = brand,
                    brandDisplayName = "Vortex Energy",
                    signingBonusDollars = 25000 + Mathf.RoundToInt(p * 500),
                    winBonusDollars = 8000 + Mathf.RoundToInt(p * 150),
                    worldRecordBonusDollars = 100000,
                    requiredPrestigeLevel = 35,
                    milestoneObjective = "Win 3 Diamond League 100m or 200m finals",
                    exclusiveGearUnlockName = "Vortex Cyan Lightning Spikes",
                    contractDurationSeasons = 2
                },
                SponsorBrand.HydroMaurten => new SponsorContractOffer
                {
                    brand = brand,
                    brandDisplayName = "HydroFuel Nutrition",
                    signingBonusDollars = 15000 + Mathf.RoundToInt(p * 350),
                    winBonusDollars = 5000 + Mathf.RoundToInt(p * 100),
                    worldRecordBonusDollars = 60000,
                    requiredPrestigeLevel = 20,
                    milestoneObjective = "Complete 5 distance races with negative splits",
                    exclusiveGearUnlockName = "Hydro Gel Pro Endurance Kit",
                    contractDurationSeasons = 1
                },
                SponsorBrand.TitaniumSpikeCo => new SponsorContractOffer
                {
                    brand = brand,
                    brandDisplayName = "Titanium Spike Labs",
                    signingBonusDollars = 35000 + Mathf.RoundToInt(p * 750),
                    winBonusDollars = 12000 + Mathf.RoundToInt(p * 200),
                    worldRecordBonusDollars = 150000,
                    requiredPrestigeLevel = 50,
                    milestoneObjective = "Break an Olympic or World Record in any discipline",
                    exclusiveGearUnlockName = "Full-Plate Titanium Laser Spikes",
                    contractDurationSeasons = 3
                },
                _ => new SponsorContractOffer
                {
                    brand = SponsorBrand.ApexAero,
                    brandDisplayName = "Apex Aero Athletics",
                    signingBonusDollars = 10000 + Mathf.RoundToInt(p * 250),
                    winBonusDollars = 4000 + Mathf.RoundToInt(p * 80),
                    worldRecordBonusDollars = 50000,
                    requiredPrestigeLevel = 10,
                    milestoneObjective = "Achieve 5 podium finishes in a single season",
                    exclusiveGearUnlockName = "Apex Featherlight Kit",
                    contractDurationSeasons = 1
                }
            };
        }
    }
}
