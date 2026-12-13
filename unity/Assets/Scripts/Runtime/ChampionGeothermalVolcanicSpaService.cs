using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Geothermal Volcanic Basalt Cave Thermal Spa Sanctuary Service.
    /// Manages the champion's private Icelandic/Tuscan geothermal volcanic mineral spring & subterranean basalt lava cave spa:
    /// 40°C silica mineral lagoons, complete systemic cortisol clearance (-65%), deep joint cartilage soothing, and +65% Legendary Wellbeing Prestige.
    /// </summary>
    public class ChampionGeothermalVolcanicSpaService : MonoBehaviour
    {
        [System.Serializable]
        public struct GeothermalSpaState
        {
            public string spaLocation;           // "Reykjanes Basalt Lava Cave Thermal Springs (40°C)"
            public float waterTemperatureCelsius;// 40.0°C
            public float cortisolReductionPct;   // -65.0%
            public float wellbeingPrestigeBonusPct;// +65.0%
            public bool isSilicaMineralBathActive;
            public string geothermalSpaManifest;
        }

        /// <summary>
        /// Pure static calculation of geothermal volcanic spa benefits and wellbeing prestige.
        /// </summary>
        public static GeothermalSpaState EvaluateGeothermalSpa(
            int spaSessionHours,
            int careerOlympicGolds)
        {
            int hours = Mathf.Clamp(spaSessionHours, 1, 6);
            float cortisol = 30.0f + ((hours / 6.0f) * 35.0f); // Up to -65%
            float prestige = Mathf.Clamp(35.0f + (hours * 5.0f) + (careerOlympicGolds * 4.0f), 35.0f, 65.0f);

            string manifest = $"GEOTHERMAL VOLCANIC SPA (40°C Silica Lagoon): {hours} Hours Immersion | Cortisol Clearance: -{cortisol:F0}% | Wellbeing Prestige: +{prestige:F0}%";

            return new GeothermalSpaState
            {
                spaLocation = "Icelandic Basalt Lava Cave Thermal Lagoon",
                waterTemperatureCelsius = 40.0f,
                cortisolReductionPct = cortisol,
                wellbeingPrestigeBonusPct = prestige,
                isSilicaMineralBathActive = true,
                geothermalSpaManifest = manifest
            };
        }
    }
}
