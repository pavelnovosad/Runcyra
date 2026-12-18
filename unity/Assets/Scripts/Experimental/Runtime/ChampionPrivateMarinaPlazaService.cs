using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Private Deep-Water Marina Plaza & Superyacht Fleet Service.
    /// Manages the champion's private waterfront marina berth in Monaco / Dubai:
    /// Docking for luxury mega-yachts and carbon tenders, 80,000 EC/week charter revenues, and +65% High-Society Prestige.
    /// </summary>
    public class ChampionPrivateMarinaPlazaService : MonoBehaviour
    {
        [System.Serializable]
        public struct MarinaPlazaState
        {
            public string marinaPortLocation;    // "Port Hercule, Monaco • Cyra Berth #1"
            public int berthedVesselsCount;      // 1 to 4 yachts/tenders
            public float weeklyCharterRevenueEc; // 80,000 EC
            public float highSocietyPrestigeBonusPct;// +65.0%
            public bool isHelipadPierEquipped;
            public string marinaOperationsManifest;
        }

        /// <summary>
        /// Pure static calculation of marina plaza operations and weekly revenues.
        /// </summary>
        public static MarinaPlazaState EvaluateMarinaPlaza(
            int vesselsCount,
            int careerOlympicGolds)
        {
            int ships = Mathf.Clamp(vesselsCount, 1, 4);
            float revenues = ships * 20000f; // 80,000 EC
            float prestige = Mathf.Clamp(35.0f + (ships * 5.0f) + (careerOlympicGolds * 2.5f), 35.0f, 65.0f);

            string manifest = $"PRIVATE MARINA [Monaco]: {ships} Berthed Superyachts | Charter Revenue: {revenues:N0} EC/week | High-Society Prestige: +{prestige:F0}%";

            return new MarinaPlazaState
            {
                marinaPortLocation = "Port Hercule, Monaco • Cyra Deep-Water Berth #1",
                berthedVesselsCount = ships,
                weeklyCharterRevenueEc = revenues,
                highSocietyPrestigeBonusPct = prestige,
                isHelipadPierEquipped = true,
                marinaOperationsManifest = manifest
            };
        }
    }
}
