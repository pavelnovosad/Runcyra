using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Olympus Peak Celestial Sovereign Sanctuary Service.
    /// Manages the champion's mythical summit sanctuary upon the golden peaks of Mount Olympus:
    /// Ambrosia fountains of divine vitality, aegis lightning aura, and +100% Olympian Supreme Godhead Sovereignty Prestige.
    /// </summary>
    public class ChampionOlympusPeakCelestialSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct OlympusPeakState
        {
            public string sanctuaryTitle;        // "Mount Olympus Celestial Sovereign Peak"
            public string mythicalResidence;     // "Golden Ambrosia Throne & Aegis Spires"
            public float olympianPrestigeBonusPct;// +100.0%
            public bool isOlympianSovereigntyAscended;
            public string olympusManifest;
        }

        /// <summary>
        /// Pure static calculation of Mount Olympus summit sanctuary operations and prestige.
        /// </summary>
        public static OlympusPeakState EvaluateOlympusSanctuary(
            int divineMillennia,
            int careerOlympicGolds)
        {
            int millennia = Mathf.Clamp(divineMillennia, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (millennia * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"MOUNT OLYMPUS PEAK: {millennia} Divine Millennia | Ambrosia Spires Active | Olympian Prestige: +{prestige:F0}% [OLYMPIAN SUPREME GODHEAD]";

            return new OlympusPeakState
            {
                sanctuaryTitle = "Mount Olympus Celestial Sovereign Peak",
                mythicalResidence = "Golden Ambrosia Throne & Aegis Spires",
                olympianPrestigeBonusPct = prestige,
                isOlympianSovereigntyAscended = true,
                olympusManifest = manifest
            };
        }
    }
}
