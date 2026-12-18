using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Celestial Valhalla Thunder-Peak Sovereign Sanctuary Service.
    /// Manages the champion's thunderous summit sanctuary perched upon supersonic lightning storm clouds in the celestial ionosphere:
    /// Hall of Eternal Lightning Bolts, mead of invincibility, and +100% Thunder-Peak Sovereign Immortality Prestige.
    /// </summary>
    public class ChampionCelestialValhallaThunderPeakSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct ThunderPeakSanctuaryState
        {
            public string sanctuaryTitle;        // "Celestial Valhalla Thunder-Peak Sovereign Sanctuary"
            public string ionosphericAtmosphere; // "Supersonic Lightning Clouds & Plasma Mead Halls"
            public float thunderPrestigeBonusPct;// +100.0%
            public bool isThunderSovereigntyAwakened;
            public string thunderManifest;
        }

        /// <summary>
        /// Pure static calculation of Thunder-Peak celestial sanctuary operations and prestige.
        /// </summary>
        public static ThunderPeakSanctuaryState EvaluateThunderSanctuary(
            int lightningEpochs,
            int careerOlympicGolds)
        {
            int epochs = Mathf.Clamp(lightningEpochs, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (epochs * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"THUNDER-PEAK SANCTUARY: {epochs} Lightning Epochs | Plasma Mead Active | Thunder Prestige: +{prestige:F0}% [THUNDER-PEAK APEX]";

            return new ThunderPeakSanctuaryState
            {
                sanctuaryTitle = "Celestial Valhalla Thunder-Peak Sovereign Sanctuary",
                ionosphericAtmosphere = "Supersonic Lightning Clouds & Plasma Mead Halls",
                thunderPrestigeBonusPct = prestige,
                isThunderSovereigntyAwakened = true,
                thunderManifest = manifest
            };
        }
    }
}
