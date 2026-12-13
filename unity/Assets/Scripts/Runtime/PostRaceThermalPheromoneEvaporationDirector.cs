using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Thermal Heat Plume & Endocrine Pheromone Evaporation Director.
    /// Simulates intense post-sprint thermal heat radiation and endocrine vapor plume:
    /// Optical atmospheric heat-shimmer refraction rising off shoulders, chest, and dynamic thermal dissipation with cool towels.
    /// </summary>
    public class PostRaceThermalPheromoneEvaporationDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct ThermalEvaporationState
        {
            public float heatPlumeRefraction01;   // 0.0 to 0.85
            public float surfaceRadiantHeatWatts; // 400W to 950W
            public bool isCoolingTowelDraped;
            public float ambientVaporShimmerIntensity01;// 0.0 to 0.90
            public string thermalPlumeReport;
        }

        /// <summary>
        /// Pure static calculation of post-sprint thermal heat plume and shimmer.
        /// </summary>
        public static ThermalEvaporationState EvaluateThermalPlume(
            float raceIntensity01,
            bool isTowelDraped = false)
        {
            if (isTowelDraped)
            {
                return new ThermalEvaporationState
                {
                    heatPlumeRefraction01 = 0.10f,
                    surfaceRadiantHeatWatts = 420.0f,
                    isCoolingTowelDraped = true,
                    ambientVaporShimmerIntensity01 = 0.05f,
                    thermalPlumeReport = "COOLING TOWEL APPLIED: Thermal heat plume contained & cooled."
                };
            }

            float watts = 450.0f + (raceIntensity01 * 480.0f);
            float refraction = (watts - 450.0f) / 500.0f * 0.80f;
            float shimmer = refraction * 1.1f;

            string report = $"THERMAL HEAT PLUME: {watts:F0}W Radiant Heat | Atmospheric Shimmer: {shimmer * 100:F0}% [EXTREME POST-SPRINT EVAPORATION]";

            return new ThermalEvaporationState
            {
                heatPlumeRefraction01 = refraction,
                surfaceRadiantHeatWatts = watts,
                isCoolingTowelDraped = false,
                ambientVaporShimmerIntensity01 = shimmer,
                thermalPlumeReport = report
            };
        }
    }
}
