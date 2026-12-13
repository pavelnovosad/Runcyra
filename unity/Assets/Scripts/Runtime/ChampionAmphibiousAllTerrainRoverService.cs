using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Luxury Amphibious 8x8 All-Terrain Expedition Rover Service.
    /// Manages the champion's custom 8x8 amphibious extreme expedition rover:
    /// Ultra-low pressure tires, 40° gradient hill climbing, aquatic lake navigation (6 km/h swimming), and +65% Off-Grid Sovereign Prestige.
    /// </summary>
    public class ChampionAmphibiousAllTerrainRoverService : MonoBehaviour
    {
        [System.Serializable]
        public struct AmphibiousRoverState
        {
            public string roverModelName;        // "Sherp Pro 8x8 Sovereign Edition"
            public int drivenWheelsCount;        // 8 wheels
            public float offGridPrestigeBonusPct;// +65.0%
            public bool isAmphibiousModeOperational;
            public string roverVehicleManifest;
        }

        /// <summary>
        /// Pure static calculation of amphibious 8x8 rover operations and prestige.
        /// </summary>
        public static AmphibiousRoverState EvaluateAmphibiousRover(
            int expeditionDays,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(expeditionDays, 3, 14);
            float prestige = Mathf.Clamp(35.0f + (days * 2.5f) + (careerOlympicGolds * 4.0f), 35.0f, 65.0f);

            string manifest = $"AMPHIBIOUS 8x8 ROVER: {days} Days Arctic/Dune Expedition | 100% Water/Land Traversal | Off-Grid Prestige: +{prestige:F0}%";

            return new AmphibiousRoverState
            {
                roverModelName = "Sherp 8x8 Expedition Sovereign",
                drivenWheelsCount = 8,
                offGridPrestigeBonusPct = prestige,
                isAmphibiousModeOperational = true,
                roverVehicleManifest = manifest
            };
        }
    }
}
