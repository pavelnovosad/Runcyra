using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Dynamic Track Surface Precipitation, Vulcanized Rubber Friction & Hydroplaning Spray Engine.
    /// Simulates World Athletics Rule TR14.2 track camber drainage, water film accumulation,
    /// dynamic friction coefficient degradation on Mondo Super X/WS surfaces, and painted lane line slip hazards.
    /// </summary>
    public static class TrackSurfacePrecipitationEngine
    {
        [Serializable]
        public struct SurfacePrecipitationState
        {
            public float rainfallIntensityMmPerHour;
            public float surfaceWaterFilmDepthMm;
            public float dynamicMondoFrictionCoeff;
            public float paintedLineFrictionCoeff;
            public float hydrodynamicSprayVolumeLiters;
            public float curveSlipProbabilityPercent;
            public bool isHydroplaningRiskActive;
            public string surfaceConditionSummary;
        }

        public const float BaseDryMondoFriction = 0.88f;         // High-traction vulcanized rubber baseline
        public const float MaxTrackCamberDrainageRate = 4.0f;     // mm/h handled by 1.0% track crossfall (Rule TR14.2)
        public const float PaintedLineFrictionFactor = 0.76f;     // White chalk/polyurethane line friction penalty when wet

        /// <summary>
        /// Computes real-time track friction, water film depth, and cornering slip risk based on precipitation and speed.
        /// </summary>
        public static SurfacePrecipitationState CalculateSurfaceState(
            float rainfallIntensityMmPerHour,
            float runnerSpeedMps = 10.5f,
            float curveRadiusM = 36.5f,
            bool isFootPlantOnPaintedLine = false)
        {
            float rainRate = Mathf.Max(0f, rainfallIntensityMmPerHour);

            // Water film accumulation: rain exceeding camber drainage slope builds standing film
            float excessRain = Mathf.Max(0f, rainRate - MaxTrackCamberDrainageRate);
            float waterFilmDepthMm = Mathf.Clamp(excessRain * 0.11f, 0f, 3.5f);

            // Dynamic friction degradation: film lubricates spike-to-track micro-texture
            float frictionDropFactor = 1.0f / (1.0f + 0.16f * waterFilmDepthMm);
            float mondoFriction = BaseDryMondoFriction * frictionDropFactor;

            // Painted line has reduced microscopic texture compared to porous Mondo
            float effectiveFriction = isFootPlantOnPaintedLine
                ? mondoFriction * PaintedLineFrictionFactor
                : mondoFriction;

            // Hydrodynamic water spray kicked up behind spikes: V_spray = k * v^2 * h_w
            float sprayVolume = 0.035f * Mathf.Pow(Mathf.Max(0f, runnerSpeedMps), 2f) * waterFilmDepthMm;

            // Centripetal acceleration on bend: a_c = v^2 / r
            float centripetalAcc = Mathf.Pow(runnerSpeedMps, 2f) / Mathf.Max(10f, curveRadiusM);
            float maxLateralAccGrip = effectiveFriction * 9.80665f;

            float slipRatio = Mathf.Clamp01(centripetalAcc / maxLateralAccGrip);
            float slipRisk = Mathf.Clamp(Mathf.Pow(slipRatio, 3.5f) * 100f, 0f, 98.0f);
            bool isHydroplaning = waterFilmDepthMm >= 1.8f && runnerSpeedMps >= 9.5f;

            string conditionDesc = waterFilmDepthMm switch
            {
                < 0.1f => "DRY MONDO TRACK [OPTIMAL TRACTION]",
                < 0.8f => "DAMP SURFACE [MINOR SPRAY / HIGH GRIP]",
                < 1.8f => "WET TRACK [NOTICEABLE ROOST SPRAY / LINE SLIP HAZARD]",
                _ => "WATERLOGGED TRACK [HIGH HYDROPLANING / CURVE SLIP HAZARD]"
            };

            string summary = $"[TRACK SURFACE METEOROLOGY]\n" +
                             $"Condition: {conditionDesc}\n" +
                             $"Rainfall: {rainRate:F1} mm/h | Water Film: {waterFilmDepthMm:F2} mm | " +
                             $"Mondo Friction (μ): {mondoFriction:F2} | Planted Friction: {effectiveFriction:F2}\n" +
                             $"Hydrodynamic Spray: {sprayVolume:F2} L/stride | Curve Slip Risk: {slipRisk:F1}% " +
                             $"{(isHydroplaning ? " [HYDROPLANING ALERT]" : "")}";

            return new SurfacePrecipitationState
            {
                rainfallIntensityMmPerHour = rainRate,
                surfaceWaterFilmDepthMm = waterFilmDepthMm,
                dynamicMondoFrictionCoeff = mondoFriction,
                paintedLineFrictionCoeff = effectiveFriction,
                hydrodynamicSprayVolumeLiters = sprayVolume,
                curveSlipProbabilityPercent = slipRisk,
                isHydroplaningRiskActive = isHydroplaning,
                surfaceConditionSummary = summary
            };
        }
    }
}
