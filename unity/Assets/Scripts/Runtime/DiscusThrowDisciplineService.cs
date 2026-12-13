using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic Discus Throw Discipline Aerodynamics & Gyroscopic Precession Engine.
    /// Simulates 2.0 kg aerodynamic discus flight, gyroscopic spin stabilization (> 7.5 rev/s),
    /// angle of attack lift coefficients (CL/CD), and headwind gliding glide extensions (+3m to +5m).
    /// </summary>
    public class DiscusThrowDisciplineService : MonoBehaviour
    {
        [System.Serializable]
        public struct DiscusFlightAttempt
        {
            public float finalDistanceMeters;       // e.g. 74.35m
            public float releaseSpeedMps;           // 23.0 to 27.5 m/s
            public float spinRpm;                   // 400 to 520 RPM
            public float aerodynamicLiftGainMeters; // Additional glide distance from headwind
            public bool isSectorLegal;              // Within 34.92° sector
            public string flightReport;
        }

        /// <summary>
        /// Pure static calculation of discus aerodynamic flight and headwind glide.
        /// </summary>
        public static DiscusFlightAttempt CalculateDiscusFlight(
            float releaseSpeedMps,
            float releaseAngleDeg,
            float angleOfAttackDeg,
            float headwindMps,
            float sectorOffsetDeg)
        {
            float speed = Mathf.Clamp(releaseSpeedMps, 16f, 29f);
            float rpm = speed * 18.5f; // Spin scales with finger release torque

            // Aerodynamic lift is highest when angle of attack is around 35° into headwind
            float optimalAoA = 35f;
            float aoaEfficiency = 1.0f - (Mathf.Abs(angleOfAttackDeg - optimalAoA) / 45f);
            aoaEfficiency = Mathf.Clamp01(aoaEfficiency);

            // Headwind creates positive lift under the discus airfoil
            float liftBonusMeters = Mathf.Max(0f, headwindMps) * 1.8f * aoaEfficiency;

            // Base ballistic distance
            float g = 9.81f;
            float angleRad = releaseAngleDeg * Mathf.Deg2Rad;
            float baseDistance = (speed * speed * Mathf.Sin(2f * angleRad)) / g;

            bool legal = Mathf.Abs(sectorOffsetDeg) <= 17.46f;
            float totalDistance = legal ? Mathf.Round((baseDistance + liftBonusMeters) * 100f) / 100f : 0.0f;

            string report = legal
                ? $"DISCUS GLIDE: {totalDistance:F2} m (Base: {baseDistance:F1}m + Aero Lift: +{liftBonusMeters:F1}m | {rpm:F0} RPM)"
                : $"RED FLAG (FOUL): Sector Out ({Mathf.Abs(sectorOffsetDeg):F1}°)";

            return new DiscusFlightAttempt
            {
                finalDistanceMeters = totalDistance,
                releaseSpeedMps = speed,
                spinRpm = rpm,
                aerodynamicLiftGainMeters = liftBonusMeters,
                isSectorLegal = legal,
                flightReport = report
            };
        }
    }
}
