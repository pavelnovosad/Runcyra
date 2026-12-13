using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Earth-Sun L1 Lagrange Point Solar Sanctuary Estate Service.
    /// Manages the champion's deep-space orbital sanctuary situated at the Earth-Sun L1 Lagrange Point (1.5 million km from Earth):
    /// Perpetual unshielded solar photon energy harvesting, zero-perturbation microgravity recovery, and +90% Interstellar Sovereign Prestige.
    /// </summary>
    public class ChampionLagrangePointOneSolarEstateService : MonoBehaviour
    {
        [System.Serializable]
        public struct LagrangeEstateState
        {
            public string sanctuaryDesignation;  // "Helios Sovereign L1 Solar Sanctuary"
            public float distanceFromEarthKm;    // 1,500,000 km
            public float interstellarPrestigeBonusPct;// +90.0%
            public bool isPerpetualSolarHarvestActive;
            public string lagrangeHabitatManifest;
        }

        /// <summary>
        /// Pure static calculation of L1 Lagrange point solar estate operations and prestige.
        /// </summary>
        public static LagrangeEstateState EvaluateLagrangeSanctuary(
            int missionDays,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(missionDays, 14, 90);
            float prestige = Mathf.Clamp(60.0f + (days * 0.35f) + (careerOlympicGolds * 4.0f), 60.0f, 90.0f);

            string manifest = $"L1 LAGRANGE POINT (1.5M km from Earth): {days} Days Solar Mission | 100% Sunlight Harvest | Interstellar Prestige: +{prestige:F0}%";

            return new LagrangeEstateState
            {
                sanctuaryDesignation = "Helios Sovereign L1 Solar Sanctuary",
                distanceFromEarthKm = 1500000.0f,
                interstellarPrestigeBonusPct = prestige,
                isPerpetualSolarHarvestActive = true,
                lagrangeHabitatManifest = manifest
            };
        }
    }
}
