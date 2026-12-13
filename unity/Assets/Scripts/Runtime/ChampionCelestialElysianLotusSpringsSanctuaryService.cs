using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Celestial Elysian Lotus-Springs Sovereign Sanctuary Service.
    /// Manages the champion's celestial mountain plateau sanctuary surrounded by sacred golden lotus springs:
    /// Crystal Lotus Pavilions of Perpetual Rejuvenation, flowing nectar fountains, and +100% Lotus-Springs Sovereign Immortality Prestige.
    /// </summary>
    public class ChampionCelestialElysianLotusSpringsSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct LotusSpringsSanctuaryState
        {
            public string sanctuaryTitle;        // "Celestial Elysian Lotus-Springs Sovereign Sanctuary"
            public string plateauArchitecture;   // "Crystal Lotus Pavilions & Ambrosial Nectar Fountains"
            public float lotusSpringsPrestigeBonusPct;// +100.0%
            public bool isLotusRejuvenationAscended;
            public string lotusSpringsManifest;
        }

        /// <summary>
        /// Pure static calculation of Lotus-Springs celestial sanctuary operations and prestige.
        /// </summary>
        public static LotusSpringsSanctuaryState EvaluateLotusSpringsSanctuary(
            int lotusMillennia,
            int careerOlympicGolds)
        {
            int millennia = Mathf.Clamp(lotusMillennia, 1, 100);
            float prestige = Mathf.Clamp(95.0f + (millennia * 0.05f) + (careerOlympicGolds * 4.0f), 95.0f, 100.0f);

            string manifest = $"LOTUS-SPRINGS SANCTUARY: {millennia} Lotus Millennia | Golden Pavilions Active | Lotus Prestige: +{prestige:F0}% [LOTUS-SPRINGS APEX]";

            return new LotusSpringsSanctuaryState
            {
                sanctuaryTitle = "Celestial Elysian Lotus-Springs Sovereign Sanctuary",
                plateauArchitecture = "Crystal Lotus Pavilions & Ambrosial Nectar Fountains",
                lotusSpringsPrestigeBonusPct = prestige,
                isLotusRejuvenationAscended = true,
                lotusSpringsManifest = manifest
            };
        }
    }
}
