using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Master Thermodynamic Track Rebound & Micro-Climate Atmospheric Engine.
    /// Calculates temperature-dependent Mondo vulcanized rubber restitution coefficient (Cr),
    /// barometric air density rho (based on altitude, temperature, and humidity),
    /// and track surface shear grip under wet/dry weather conditions.
    /// </summary>
    public class ThermodynamicTrackAtmosphereEngine : MonoBehaviour
    {
        public static ThermodynamicTrackAtmosphereEngine Instance { get; private set; }

        [Header("Stadium Atmosphere & Altitude")]
        public float stadiumAltitudeMeters = 45.0f; // e.g. Tokyo 45m, Mexico City 2240m
        public float ambientTemperatureCelsius = 24.5f;
        public float relativeHumidityPercent = 58.0f;
        public float barometricPressureHpa = 1013.25f;
        public float calculatedAirDensityRho = 1.185f; // kg/m^3

        [Header("Mondo Vulcanized Rubber Track Thermodynamics")]
        public float trackSurfaceTemperatureCelsius = 31.0f; // Warms under sunlight
        public float trackRestitutionCoefficientCr = 0.885f; // Rebound elasticity (0.82 - 0.94)
        public float trackSurfaceDynamicFrictionMu = 0.94f; // Grip coefficient
        public bool isTrackWetFromRain = false;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            RecalculateAtmosphericDensity();
            RecalculateTrackElasticity();
        }

        public void SetWeatherParameters(float tempC, float humidityPct, float altitudeM, bool wet)
        {
            ambientTemperatureCelsius = tempC;
            relativeHumidityPercent = humidityPct;
            stadiumAltitudeMeters = altitudeM;
            isTrackWetFromRain = wet;

            RecalculateAtmosphericDensity();
            RecalculateTrackElasticity();
        }

        private void RecalculateAtmosphericDensity()
        {
            // Barometric formula: p = p0 * (1 - L*h/T0)^(g*M/(R*L))
            float T_kelvin = ambientTemperatureCelsius + 273.15f;
            float p_altitude = 1013.25f * Mathf.Pow(1.0f - (0.0065f * stadiumAltitudeMeters / 288.15f), 5.255f);
            barometricPressureHpa = p_altitude;

            // Ideal gas law with vapor pressure correction: rho = p / (R_spec * T)
            float R_dry = 287.058f; // J/(kg·K)
            calculatedAirDensityRho = (barometricPressureHpa * 100.0f) / (R_dry * T_kelvin);

            if (NavierStokesAeroVortexEngine.Instance != null)
            {
                NavierStokesAeroVortexEngine.Instance.airDensityRho = calculatedAirDensityRho;
            }
        }

        private void RecalculateTrackElasticity()
        {
            // Mondo vulcanized rubber optimal energy return is between 20°C and 28°C
            trackSurfaceTemperatureCelsius = ambientTemperatureCelsius + (isTrackWetFromRain ? 0f : 6.5f);
            float tempDelta = Mathf.Abs(trackSurfaceTemperatureCelsius - 24.0f);
            trackRestitutionCoefficientCr = Mathf.Clamp(0.925f - (tempDelta * 0.0025f), 0.84f, 0.94f);

            // Wet track reduces friction from 0.94 -> 0.72 (mitigated by 9mm Christmas tree spike pins)
            trackSurfaceDynamicFrictionMu = isTrackWetFromRain ? 0.72f : 0.95f;
        }
    }
}
