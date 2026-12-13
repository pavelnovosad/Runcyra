using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Celestial Elysian Diamond-Peak Sovereign Sanctuary Service.
    /// Manages the champion's diamond mountain summit sanctuary crowning the stratosphere:
    /// Prismatic Diamond Crystal Spires of Invincibility, harmonic photon resonance springs, and +100% Diamond-Peak Sovereign Immortality Prestige.
    /// </summary>
    public class ChampionCelestialElysianDiamondPeakSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct DiamondPeakSanctuaryState
        {
            public string sanctuaryTitle;        // "Celestial Elysian Diamond-Peak Sovereign Sanctuary"
            public string diamondArchitecture;   // "Prismatic Diamond Spires & Harmonic Photon Fountains"
            public float diamondPrestigeBonusPct;// +100.0%
            public bool isDiamondApexEnlightened;
            public string diamondManifest;
        }

        /// <summary>
        /// Pure static calculation of Diamond-Peak celestial sanctuary operations and prestige.
        /// </summary>
        public static DiamondPeakSanctuaryState EvaluateDiamondPeakSanctuary(
            int diamondEpochs,
            int careerOlympicGolds)
        {
            int epochs = Mathf.Clamp(diamondEpochs, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (epochs * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"DIAMOND-PEAK SANCTUARY: {epochs} Diamond Epochs | Prismatic Spires Active | Diamond Prestige: +{prestige:F0}% [DIAMOND-PEAK APEX]";

            return new DiamondPeakSanctuaryState
            {
                sanctuaryTitle = "Celestial Elysian Diamond-Peak Sovereign Sanctuary",
                diamondArchitecture = "Prismatic Diamond Spires & Harmonic Photon Fountains",
                diamondPrestigeBonusPct = prestige,
                isDiamondApexEnlightened = true,
                diamondManifest = manifest
            };
        }
    }
}
