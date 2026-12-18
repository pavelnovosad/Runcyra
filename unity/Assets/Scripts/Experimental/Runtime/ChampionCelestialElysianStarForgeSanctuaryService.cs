using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Celestial Elysian Star-Forge Sovereign Sanctuary Service.
    /// Manages the champion's supreme cosmic forge sanctuary blazing within the thermonuclear heart of a celestial stellar nursery:
    /// Cosmic Star-Anvil of Immortality, stellar plasma healing fountains, and +100% Star-Forge Sovereign Immortality Prestige.
    /// </summary>
    public class ChampionCelestialElysianStarForgeSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct StarForgeSanctuaryState
        {
            public string sanctuaryTitle;        // "Celestial Elysian Star-Forge Sovereign Sanctuary"
            public string stellarArchitecture;   // "Cosmic Star-Anvil & Thermonuclear Plasma Fountains"
            public float starForgePrestigeBonusPct;// +100.0%
            public bool isStellarForgeIgnited;
            public string starForgeManifest;
        }

        /// <summary>
        /// Pure static calculation of Star-Forge celestial sanctuary operations and prestige.
        /// </summary>
        public static StarForgeSanctuaryState EvaluateStarForgeSanctuary(
            int stellarEpochs,
            int careerOlympicGolds)
        {
            int epochs = Mathf.Clamp(stellarEpochs, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (epochs * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"STAR-FORGE SANCTUARY: {epochs} Stellar Epochs | Cosmic Star-Anvil Active | Star-Forge Prestige: +{prestige:F0}% [STAR-FORGE APEX]";

            return new StarForgeSanctuaryState
            {
                sanctuaryTitle = "Celestial Elysian Star-Forge Sovereign Sanctuary",
                stellarArchitecture = "Cosmic Star-Anvil & Thermonuclear Plasma Fountains",
                starForgePrestigeBonusPct = prestige,
                isStellarForgeIgnited = true,
                starForgeManifest = manifest
            };
        }
    }
}
