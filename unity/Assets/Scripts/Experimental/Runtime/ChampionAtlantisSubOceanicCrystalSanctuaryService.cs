using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Atlantis Sub-Oceanic Crystal Sovereign Sanctuary Service.
    /// Manages the champion's sunken mythical crystal metropolis resting 4000m beneath the Atlantic abyss:
    /// Orichalcum resonant energy monoliths, geothermal hydrothermal mineral baths, and +100% Oceanic Sovereign Atlantean Immortality Prestige.
    /// </summary>
    public class ChampionAtlantisSubOceanicCrystalSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct AtlantisSanctuaryState
        {
            public string sanctuaryTitle;        // "Atlantis Sub-Oceanic Crystal Sanctuary"
            public string abyssalArchitecture;   // "Orichalcum Crystal Monoliths & Geothermal Baths"
            public float atlanteanPrestigeBonusPct;// +100.0%
            public bool isAtlanteanDominionAwakened;
            public string atlantisManifest;
        }

        /// <summary>
        /// Pure static calculation of Atlantis abyssal crystal sanctuary operations and prestige.
        /// </summary>
        public static AtlantisSanctuaryState EvaluateAtlantisSanctuary(
            int oceanCenturies,
            int careerOlympicGolds)
        {
            int centuries = Mathf.Clamp(oceanCenturies, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (centuries * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"ATLANTIS SANCTUARY: {centuries} Ocean Centuries | Orichalcum Monoliths Active | Atlantean Prestige: +{prestige:F0}% [ATLANTIS APEX]";

            return new AtlantisSanctuaryState
            {
                sanctuaryTitle = "Atlantis Sub-Oceanic Crystal Sanctuary",
                abyssalArchitecture = "Orichalcum Crystal Monoliths & Geothermal Baths",
                atlanteanPrestigeBonusPct = prestige,
                isAtlanteanDominionAwakened = true,
                atlantisManifest = manifest
            };
        }
    }
}
