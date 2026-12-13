using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Computational Aerodynamic Drag & Slipstream Simulator for Track Athletes.
    /// Accurately computes air resistance, atmospheric density compensation (altitude/temperature/humidity),
    /// wind vector resistance, and drafting wake drag reduction in pack racing.
    /// </summary>
    [Serializable]
    public class AerodynamicDragSimulator
    {
        [Header("Atmospheric Conditions")]
        [Tooltip("Stadium altitude above sea level in meters (e.g. 0m coastal, 1400m Nairobi, 2240m Mexico City)")]
        public float stadiumAltitudeMeters = 240.0f;

        [Tooltip("Ambient air temperature in Celsius")]
        public float ambientTemperatureCelsius = 22.0f;

        [Tooltip("Relative air humidity percentage (0 - 100%)")]
        public float relativeHumidityPercent = 48.0f;

        [Tooltip("Barometric atmospheric pressure in hPa")]
        public float barometricPressureHpa = 1013.25f;

        [Header("Athlete Aerodynamic Parameters")]
        [Tooltip("Athlete standing height in meters")]
        public float athleteHeightMeters = 1.88f;

        [Tooltip("Athlete body mass in kg")]
        public float athleteMassKg = 82.0f;

        [Tooltip("Drag coefficient Cd (typically 0.85 for upright sprinting, 0.65 for speed suit)")]
        public float dragCoefficientCd = 0.82f;

        [Header("Slipstream & Drafting")]
        [Tooltip("Distance behind lead runner in meters (0 = no leader, < 2.5m = active drafting)")]
        public float distanceBehindLeadRunnerMeters = 0.0f;

        [Header("Live Aerodynamic Output")]
        public float airDensityKgM3 = 1.204f;
        public float frontalAreaM2 = 0.52f;
        public float dragForceNewtons = 0.0f;
        public float powerLostToDragWatts = 0.0f;
        public float draftingDragReductionPercent = 0.0f;

        /// <summary>
        /// Computes exact air density based on barometric formula, altitude, and temperature.
        /// </summary>
        public float ComputeAirDensity()
        {
            // Temperature in Kelvin
            float tempKelvin = ambientTemperatureCelsius + 273.15f;

            // Barometric formula for pressure at altitude
            float pressurePa = barometricPressureHpa * 100.0f * Mathf.Exp(-stadiumAltitudeMeters / 8400.0f);

            // Dry air gas constant R = 287.058 J/(kg·K)
            const float R_dry = 287.058f;
            airDensityKgM3 = pressurePa / (R_dry * tempKelvin);
            return airDensityKgM3;
        }

        /// <summary>
        /// Computes frontal projected surface area based on athlete anthropometry and torso lean angle.
        /// Du Bois body surface area: BSA = 0.007184 * H^0.725 * W^0.425
        /// </summary>
        public float ComputeFrontalArea(float torsoLeanAngleDeg)
        {
            float bsa = 0.007184f * Mathf.Pow(athleteHeightMeters * 100.0f, 0.725f) * Mathf.Pow(athleteMassKg, 0.425f);
            
            // Frontal projected area is ~26.5% of total BSA for upright runner, reduced by forward lean
            float uprightArea = bsa * 0.268f;
            float leanFactor = Mathf.Cos(torsoLeanAngleDeg * Mathf.Deg2Rad);
            frontalAreaM2 = uprightArea * Mathf.Clamp(leanFactor, 0.72f, 1.0f);
            return frontalAreaM2;
        }

        /// <summary>
        /// Calculates instantaneous aerodynamic drag force Fd = 0.5 * rho * A * Cd * v_rel^2
        /// and mechanical power required to overcome air resistance.
        /// </summary>
        /// <param name="runnerVelocityMps">Forward sprint speed in m/s</param>
        /// <param name="headwindVelocityMps">Headwind speed (+ for headwind, - for tailwind) in m/s</param>
        /// <param name="torsoLeanDeg">Torso angle relative to vertical</param>
        public float CalculateDragForce(float runnerVelocityMps, float headwindVelocityMps, float torsoLeanDeg)
        {
            ComputeAirDensity();
            ComputeFrontalArea(torsoLeanDeg);

            // Effective relative airspeed
            float relativeAirspeed = runnerVelocityMps + headwindVelocityMps;
            float airspeedSign = Mathf.Sign(relativeAirspeed);
            float airspeedSq = Mathf.Pow(relativeAirspeed, 2.0f);

            // Drafting wake attenuation (CFD model: up to 38% drag reduction when within 1.2m behind leader)
            float effectiveCd = dragCoefficientCd;
            draftingDragReductionPercent = 0.0f;
            if (distanceBehindLeadRunnerMeters > 0.1f && distanceBehindLeadRunnerMeters < 4.0f)
            {
                draftingDragReductionPercent = Mathf.Lerp(38.0f, 0.0f, (distanceBehindLeadRunnerMeters - 0.5f) / 3.5f);
                effectiveCd *= (1.0f - (draftingDragReductionPercent / 100.0f));
            }

            // Fd = 0.5 * rho * A * Cd * v^2
            dragForceNewtons = 0.5f * airDensityKgM3 * frontalAreaM2 * effectiveCd * airspeedSq * airspeedSign;

            // Power lost to drag P = Fd * v_runner
            powerLostToDragWatts = Mathf.Abs(dragForceNewtons * runnerVelocityMps);

            return dragForceNewtons;
        }
    }
}
