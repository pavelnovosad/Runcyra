using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion 50-Knot Carbon-Fiber Hydrofoil Foiling Chase Boat Service.
    /// Manages the champion's custom 12m carbon-fiber electric hydrofoil chase tender:
    /// 50-knot foiling flight elevation above waves, zero sea-sickness hydro-flight, silent electric propulsion, and +65% High-Tech Nautical Prestige.
    /// </summary>
    public class ChampionCarbonHydrofoilChaseBoatService : MonoBehaviour
    {
        [System.Serializable]
        public struct HydrofoilChaseBoatState
        {
            public string vesselModelName;       // "Candela C-8 / Persico Carbon Foiler"
            public float topFoilingSpeedKnots;   // 50.0 knots
            public float nauticalPrestigeBonusPct;// +65.0%
            public bool isHydrofoilFlightActive;
            public string hydrofoilVesselManifest;
        }

        /// <summary>
        /// Pure static calculation of carbon hydrofoil vessel operations and prestige.
        /// </summary>
        public static HydrofoilChaseBoatState EvaluateHydrofoil(
            int foilingHours,
            int careerOlympicGolds)
        {
            int hours = Mathf.Clamp(foilingHours, 2, 10);
            float prestige = Mathf.Clamp(35.0f + (hours * 3.0f) + (careerOlympicGolds * 4.0f), 35.0f, 65.0f);

            string manifest = $"CARBON HYDROFOIL (50 Knots): {hours} Hours Foiling Flight | Zero Wave Slamming | High-Tech Prestige: +{prestige:F0}%";

            return new HydrofoilChaseBoatState
            {
                vesselModelName = "Persico Carbon Foiler 12M",
                topFoilingSpeedKnots = 50.0f,
                nauticalPrestigeBonusPct = prestige,
                isHydrofoilFlightActive = true,
                hydrofoilVesselManifest = manifest
            };
        }
    }
}
