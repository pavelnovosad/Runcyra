using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Lunar South Pole Shackleton Crater Dome Habitat Service.
    /// Manages the champion's private lunar base situated on the rim of Shackleton Crater (South Pole of the Moon, 1/6th Earth gravity):
    /// 3D-sintered regolith radiation dome, low-gravity joint decompression, constant solar illumination, and +80% Interplanetary Sovereign Prestige.
    /// </summary>
    public class ChampionLunarSouthPoleDomeHabitatService : MonoBehaviour
    {
        [System.Serializable]
        public struct LunarHabitatState
        {
            public string lunarBaseName;         // "Artemis Sovereign Shackleton Dome"
            public float lunarGravityRatio;      // 0.166g (1/6th gravity)
            public float interplanetaryPrestigeBonusPct;// +80.0%
            public bool isSolarPowerPerpetual;
            public string lunarHabitatManifest;
        }

        /// <summary>
        /// Pure static calculation of private lunar habitat operations and prestige.
        /// </summary>
        public static LunarHabitatState EvaluateLunarHabitat(
            int daysOnMoon,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(daysOnMoon, 7, 30);
            float prestige = Mathf.Clamp(45.0f + (days * 1.5f) + (careerOlympicGolds * 4.0f), 45.0f, 80.0f);

            string manifest = $"LUNAR SHACKLETON DOME (0.166g • South Pole): {days} Days on Moon | Earth-Rise View | Interplanetary Prestige: +{prestige:F0}%";

            return new LunarHabitatState
            {
                lunarBaseName = "Artemis Sovereign Shackleton Dome",
                lunarGravityRatio = 0.166f,
                interplanetaryPrestigeBonusPct = prestige,
                isSolarPowerPerpetual = true,
                lunarHabitatManifest = manifest
            };
        }
    }
}
