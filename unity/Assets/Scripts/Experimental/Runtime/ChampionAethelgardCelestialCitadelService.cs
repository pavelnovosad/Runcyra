using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Aethelgard Celestial Citadel Sovereign Sanctuary Service.
    /// Manages the champion's ethereal sky citadel hovering above multidimensional hyperspace planes:
    /// Resonant crystal spires, harmonic celestial photon bath, and +100% Celestial Sovereign Apex Transcendence Prestige.
    /// </summary>
    public class ChampionAethelgardCelestialCitadelService : MonoBehaviour
    {
        [System.Serializable]
        public struct CelestialCitadelState
        {
            public string citadelDesignation;    // "Aethelgard High Sovereign Citadel"
            public string architecturalStructure;// "Hyper-Dimensional Resonant Crystal Spires"
            public float celestialPrestigeBonusPct;// +100.0%
            public bool isCelestialHarmonicsActive;
            public string citadelManifest;
        }

        /// <summary>
        /// Pure static calculation of Aethelgard celestial citadel operations and prestige.
        /// </summary>
        public static CelestialCitadelState EvaluateCelestialCitadel(
            int celestialCenturies,
            int careerOlympicGolds)
        {
            int centuries = Mathf.Clamp(celestialCenturies, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (centuries * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"AETHELGARD CELESTIAL CITADEL: {centuries} Centuries | Crystalline Spires Active | Celestial Prestige: +{prestige:F0}% [CELESTIAL APEX]";

            return new CelestialCitadelState
            {
                citadelDesignation = "Aethelgard High Sovereign Citadel",
                architecturalStructure = "Hyper-Dimensional Resonant Crystal Spires",
                celestialPrestigeBonusPct = prestige,
                isCelestialHarmonicsActive = true,
                citadelManifest = manifest
            };
        }
    }
}
