using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Celestial Elysian Dragon-Peak Sovereign Sanctuary Service.
    /// Manages the champion's mythic mountain summit sanctuary crowned by celestial astral dragons:
    /// Dragon-Fire Thermal Springs of Immortality, golden scales pavilions, and +100% Dragon-Peak Sovereign Immortality Prestige.
    /// </summary>
    public class ChampionCelestialElysianDragonPeakSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct DragonPeakSanctuaryState
        {
            public string sanctuaryTitle;        // "Celestial Elysian Dragon-Peak Sovereign Sanctuary"
            public string summitArchitecture;    // "Astral Dragon-Fire Springs & Golden Scales Pavilions"
            public float dragonPeakPrestigeBonusPct;// +100.0%
            public bool isDragonFireAwakened;
            public string dragonPeakManifest;
        }

        /// <summary>
        /// Pure static calculation of Dragon-Peak celestial sanctuary operations and prestige.
        /// </summary>
        public static DragonPeakSanctuaryState EvaluateDragonPeakSanctuary(
            int dragonEpochs,
            int careerOlympicGolds)
        {
            int epochs = Mathf.Clamp(dragonEpochs, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (epochs * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"DRAGON-PEAK SANCTUARY: {epochs} Dragon Epochs | Dragon-Fire Springs Active | Dragon Prestige: +{prestige:F0}% [DRAGON-PEAK APEX]";

            return new DragonPeakSanctuaryState
            {
                sanctuaryTitle = "Celestial Elysian Dragon-Peak Sovereign Sanctuary",
                summitArchitecture = "Astral Dragon-Fire Springs & Golden Scales Pavilions",
                dragonPeakPrestigeBonusPct = prestige,
                isDragonFireAwakened = true,
                dragonPeakManifest = manifest
            };
        }
    }
}
