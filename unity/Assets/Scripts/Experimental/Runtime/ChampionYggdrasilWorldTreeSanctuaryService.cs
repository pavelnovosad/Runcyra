using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Yggdrasil World Tree Sovereign Sanctuary Service.
    /// Manages the champion's cosmological sanctuary at the roots and celestial canopy of the Yggdrasil World Tree:
    /// Well of Mímir divine athletic wisdom, sacred golden sap of immortality, and +100% Cosmological Sovereign World-Tree Immortality Prestige.
    /// </summary>
    public class ChampionYggdrasilWorldTreeSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct YggdrasilSanctuaryState
        {
            public string sanctuaryTitle;        // "Yggdrasil World Tree Sovereign Roots"
            public string cosmicCanopy;          // "Celestial Nine-Realm Canopy & Mímir Well"
            public float worldTreePrestigeBonusPct;// +100.0%
            public bool isCosmologicalTreeAscended;
            public string yggdrasilManifest;
        }

        /// <summary>
        /// Pure static calculation of Yggdrasil World Tree sanctuary operations and prestige.
        /// </summary>
        public static YggdrasilSanctuaryState EvaluateYggdrasilSanctuary(
            int cosmicEpochs,
            int careerOlympicGolds)
        {
            int epochs = Mathf.Clamp(cosmicEpochs, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (epochs * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"YGGDRASIL SANCTUARY: {epochs} Cosmic Epochs | Nine-Realm Canopy Active | World-Tree Prestige: +{prestige:F0}% [YGGDRASIL APEX]";

            return new YggdrasilSanctuaryState
            {
                sanctuaryTitle = "Yggdrasil World Tree Sovereign Roots",
                cosmicCanopy = "Celestial Nine-Realm Canopy & Mímir Well",
                worldTreePrestigeBonusPct = prestige,
                isCosmologicalTreeAscended = true,
                yggdrasilManifest = manifest
            };
        }
    }
}
