using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Multi-Million Sponsorship Contract & High-Tech Campus Empire Service.
    /// Manages corporate endorsements (Luxury Chronographs, Global Apparel, Bio-Tech Labs),
    /// press conference morale multipliers, and high-tech athlete campus construction (Wind Tunnel, Cryo-Labs) for passive offline revenue.
    /// </summary>
    public class ChampionSponsorshipContractEmpireService : MonoBehaviour
    {
        [System.Serializable]
        public struct SponsorshipEmpireState
        {
            public int activeSponsorshipContractsCount;// e.g. 5 global deals
            public float annualEndorsementIncomeEc;   // e.g. 2,500,000 EC
            public float campusPassiveBonusPct;       // +45.0% offline gains
            public float brandReputationPrestigePct;  // +75.0%
            public bool isWindTunnelOperational;
            public string sponsorshipEmpireManifest;
        }

        /// <summary>
        /// Pure static calculation of sponsorship contracts and campus empire revenue.
        /// </summary>
        public static SponsorshipEmpireState EvaluateEmpire(
            int contractsCount,
            int campusFacilityUpgrades,
            int careerOlympicGolds)
        {
            int deals = Mathf.Clamp(contractsCount, 1, 8);
            int campus = Mathf.Clamp(campusFacilityUpgrades, 1, 10);
            float income = deals * 500000.0f; // Up to 4,000,000 EC
            float passive = campus * 4.5f;    // Up to +45%
            float prestige = Mathf.Clamp(40.0f + (deals * 3.5f) + (careerOlympicGolds * 4.0f), 40.0f, 75.0f);

            string manifest = $"SPONSORSHIP EMPIRE: {deals} Global Deals ({income:N0} EC/yr) | Campus Level {campus} (+{passive:F0}% Passive) | Prestige: +{prestige:F0}%";

            return new SponsorshipEmpireState
            {
                activeSponsorshipContractsCount = deals,
                annualEndorsementIncomeEc = income,
                campusPassiveBonusPct = passive,
                brandReputationPrestigePct = prestige,
                isWindTunnelOperational = true,
                sponsorshipEmpireManifest = manifest
            };
        }
    }
}
