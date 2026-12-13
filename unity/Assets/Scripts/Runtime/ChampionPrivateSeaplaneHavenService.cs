using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Private Amphibious Seaplane Haven & Island Hangar Service.
    /// Manages the champion's private tropical atoll amphibious seaplane haven:
    /// Twin-Otter luxury seaplane hangar, deep lagoon landing runway, 120,000 EC weekly VIP charter royalties, and +65% Exotic Prestige.
    /// </summary>
    public class ChampionPrivateSeaplaneHavenService : MonoBehaviour
    {
        [System.Serializable]
        public struct SeaplaneHavenState
        {
            public string havenLocation;         // "Polynesian Coral Atoll Lagoon"
            public int berthedSeaplanesCount;    // e.g. 2 amphibious planes
            public float weeklyCharterRevenueEc; // 120,000 EC
            public float exoticPrestigeBonusPct; // +65.0%
            public bool isLagoonRunwayOperational;
            public string seaplaneHavenManifest;
        }

        /// <summary>
        /// Pure static calculation of seaplane haven operations and exotic prestige.
        /// </summary>
        public static SeaplaneHavenState EvaluateSeaplaneHaven(
            int seaplanesCount,
            int careerOlympicGolds)
        {
            int planes = Mathf.Clamp(seaplanesCount, 1, 3);
            float revenue = planes * 60000.0f; // Up to 180,000 EC
            float prestige = Mathf.Clamp(35.0f + (planes * 10.0f) + (careerOlympicGolds * 3.5f), 35.0f, 65.0f);

            string manifest = $"SEAPLANE HAVEN (Lagoon Base): {planes} Amphibious Aircraft Active | Weekly Charter: {revenue:N0} EC | Exotic Prestige: +{prestige:F0}%";

            return new SeaplaneHavenState
            {
                havenLocation = "Private Coral Lagoon Seaplane Haven",
                berthedSeaplanesCount = planes,
                weeklyCharterRevenueEc = revenue,
                exoticPrestigeBonusPct = prestige,
                isLagoonRunwayOperational = true,
                seaplaneHavenManifest = manifest
            };
        }
    }
}
