using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Martian Olympus Mons Caldera Biodome Sanctuary Service.
    /// Manages the champion's interplanetary biodome sanctuary situated on the caldera rim of Olympus Mons (Mars, 21 km altitude, 0.38g gravity):
    /// Pressurized botanical biospheres, low-gravity neuromuscular adaptation, Martian sunsets, and +85% Interplanetary Apex Sovereign Prestige.
    /// </summary>
    public class ChampionMartianOlympusMonsSanctuaryService : MonoBehaviour
    {
        [System.Serializable]
        public struct MartianSanctuaryState
        {
            public string sanctuaryName;         // "Ares Sovereign Olympus Mons Caldera"
            public float martianGravityRatio;    // 0.380g
            public float summitElevationKm;      // 21.2 km
            public float interplanetaryPrestigeBonusPct;// +85.0%
            public bool isPressurizedBiodomeOperational;
            public string martianSanctuaryManifest;
        }

        /// <summary>
        /// Pure static calculation of Martian sanctuary operations and prestige.
        /// </summary>
        public static MartianSanctuaryState EvaluateMartianSanctuary(
            int solDaysOnMars,
            int careerOlympicGolds)
        {
            int sols = Mathf.Clamp(solDaysOnMars, 10, 60);
            float prestige = Mathf.Clamp(50.0f + (sols * 0.60f) + (careerOlympicGolds * 4.0f), 50.0f, 85.0f);

            string manifest = $"OLYMPUS MONS SANCTUARY (0.38g • 21km Caldera): {sols} Sols on Mars | Pressurized Biodome | Interplanetary Apex Prestige: +{prestige:F0}%";

            return new MartianSanctuaryState
            {
                sanctuaryName = "Ares Sovereign Olympus Mons Caldera",
                martianGravityRatio = 0.380f,
                summitElevationKm = 21.2f,
                interplanetaryPrestigeBonusPct = prestige,
                isPressurizedBiodomeOperational = true,
                martianSanctuaryManifest = manifest
            };
        }
    }
}
