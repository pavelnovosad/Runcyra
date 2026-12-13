using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Stadium Cantilever Presidential Penthouse & Sky-Helipad Service.
    /// Manages the champion's private architectural sky-penthouse integrated into the stadium roof structure:
    /// Panoramic glass floors over the 100m straightaway, private rooftop helipad, and +70% Sovereign VIP Prestige.
    /// </summary>
    public class ChampionStadiumPresidentialPenthouseService : MonoBehaviour
    {
        [System.Serializable]
        public struct PresidentialPenthouseState
        {
            public string penthouseLocation;     // "Stadium Cantilever Sky-Wing • Suite #001"
            public float cantileverElevationMeters;// 45.0m above track
            public float sovereignVipPrestigeBonusPct;// +70.0%
            public bool isGlassFloorActive;
            public bool isRooftopHelipadOperational;
            public string penthouseManifest;
        }

        /// <summary>
        /// Pure static calculation of stadium presidential penthouse and sovereign prestige.
        /// </summary>
        public static PresidentialPenthouseState EvaluatePenthouse(
            int careerOlympicGolds,
            bool hasWorldRecord)
        {
            float prestige = (careerOlympicGolds * 10.0f) + (hasWorldRecord ? 30.0f : 15.0f);
            prestige = Mathf.Clamp(prestige, 40.0f, 70.0f);

            string manifest = $"PRESIDENTIAL SKY-PENTHOUSE (45m Altitude): Panoramic Glass Floor Over 100m Finish | Helipad Operational (+{prestige:F0}% Sovereign Prestige)";

            return new PresidentialPenthouseState
            {
                penthouseLocation = "Stadium Roof Cantilever Sky-Suite #001",
                cantileverElevationMeters = 45.0f,
                sovereignVipPrestigeBonusPct = prestige,
                isGlassFloorActive = true,
                isRooftopHelipadOperational = true,
                penthouseManifest = manifest
            };
        }
    }
}
