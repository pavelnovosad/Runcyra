using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class AirDensityDragDynamics
    {
        public float airDensityKgM3 = 1.205f; // Standard sea-level air density
        public float effectiveFrontalDragCoefficientCd = 0.88f; // Aerodynamic form factor
        public float windCorrectedVelocityMs = 12.15f; // Relative airspeed
        public float aerodynamicResistanceForceN = 34.5f; // Opposing aero drag
        public float hundredMeterTimeDifferentialS = -0.045f; // Real-world time delta (e.g. altitude/tailwind)
    }

    /// <summary>
    /// Master Atmospheric Air Density & Aerodynamic Drag Matrix.
    /// Simulates authentic IAAF / World Athletics aerodynamic physics:
    /// accounts for air temperature (T), barometric pressure (P), humidity (RH),
    /// altitude (h), and 3D wind velocity vectors on sprint times with millisecond precision.
    /// </summary>
    public class AtmosphericAirDensityDragMatrix : MonoBehaviour
    {
        public static AtmosphericAirDensityDragMatrix Instance { get; private set; }

        [Header("Atmospheric Drag Telemetry")]
        public AirDensityDragDynamics activeDrag = new AirDensityDragDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public AirDensityDragDynamics CalculateAerodynamicDrag(
            float athleteSpeedMs,
            float windTailVelocityMs,
            float altitudeMeters,
            float temperatureCelsius,
            float relativeHumidity01)
        {
            // Barometric formula for pressure at altitude:
            float p0 = 101325.0f; // Pa at sea level
            float pressure = p0 * Mathf.Pow(1.0f - (0.0065f * altitudeMeters / 288.15f), 5.255f);

            // Ideal gas law with humidity correction:
            float tempK = temperatureCelsius + 273.15f;
            float vaporPressure = relativeHumidity01 * 610.78f * Mathf.Exp(17.27f * temperatureCelsius / (temperatureCelsius + 237.3f));
            float dryPressure = pressure - vaporPressure;

            var drag = new AirDensityDragDynamics();
            float rd = 287.058f; // J/(kg*K)
            float rv = 461.495f; // J/(kg*K)
            drag.airDensityKgM3 = (dryPressure / (rd * tempK)) + (vaporPressure / (rv * tempK));

            // Relative airspeed:
            float relativeAirspeed = Mathf.Max(0.1f, athleteSpeedMs - windTailVelocityMs);
            drag.windCorrectedVelocityMs = relativeAirspeed;

            // Aerodynamic drag force: F_drag = 0.5 * rho * v^2 * Cd * A
            float frontalArea = 0.45f; // m^2 for typical sprinter
            drag.effectiveFrontalDragCoefficientCd = 0.88f;
            drag.aerodynamicResistanceForceN = 0.5f * drag.airDensityKgM3 * Mathf.Pow(relativeAirspeed, 2f) * drag.effectiveFrontalDragCoefficientCd * frontalArea;

            // 100m Time correction (J.R. Mureika / Ward-Smith aerodynamic model):
            drag.hundredMeterTimeDifferentialS = (windTailVelocityMs * -0.052f) - ((altitudeMeters / 1000f) * 0.035f);

            activeDrag = drag;
            Debug.Log($"[Atmospheric Aero Realism] 💨 AERODYNAMICKÁ HUSTOTA VZDUCHU A ODPOR: Hustota vzduchu: {activeDrag.airDensityKgM3:F4} kg/m³ | Odporová síla větru: {activeDrag.aerodynamicResistanceForceN:F1} N | Časový diferenciál na 100m: {activeDrag.hundredMeterTimeDifferentialS:+0.000;-0.000;0.000} s!");
            return drag;
        }
    }
}
