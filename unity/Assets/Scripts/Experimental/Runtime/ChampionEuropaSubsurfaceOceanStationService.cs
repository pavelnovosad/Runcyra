using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Jovian Europa Sub-Surface Ocean Orbital Research Station Service.
    /// Manages the champion's outer-solar-system research sanctuary in orbit around Jupiter's icy moon Europa:
    /// Sub-surface hydrothermal ocean hydrothermal energy taps, cryogenic radiation-shielded habitat, and +95% Jovian Sovereign Apex Prestige.
    /// </summary>
    public class ChampionEuropaSubsurfaceOceanStationService : MonoBehaviour
    {
        [System.Serializable]
        public struct EuropaStationState
        {
            public string stationDesignation;    // "Europa Deep Ocean Sovereign Apex"
            public float orbitalDistanceJupiterKm;// 670,900 km
            public float jovianPrestigeBonusPct; // +95.0%
            public bool isHydrothermalEnergyTapped;
            public string europaStationManifest;
        }

        /// <summary>
        /// Pure static calculation of Europa station operations and prestige.
        /// </summary>
        public static EuropaStationState EvaluateEuropaStation(
            int expeditionMonths,
            int careerOlympicGolds)
        {
            int months = Mathf.Clamp(expeditionMonths, 3, 24);
            float prestige = Mathf.Clamp(70.0f + (months * 1.0f) + (careerOlympicGolds * 4.0f), 70.0f, 95.0f);

            string manifest = $"EUROPA OCEAN SANCTUARY (Jupiter Orbit): {months} Months Expedition | Hydrothermal Tap Active | Jovian Prestige: +{prestige:F0}%";

            return new EuropaStationState
            {
                stationDesignation = "Europa Deep Ocean Sovereign Apex",
                orbitalDistanceJupiterKm = 670900.0f,
                jovianPrestigeBonusPct = prestige,
                isHydrothermalEnergyTapped = true,
                europaStationManifest = manifest
            };
        }
    }
}
