using System;
using UnityEngine;

namespace RunCyra.Disciplines
{
    /// <summary>
    /// 6-DOF Aerodynamic Javelin Flight Simulator.
    /// Simulates aerodynamic lift and drag polars as functions of angle of attack (alpha),
    /// pitch moment stability (IAAF 1986 CG forward shift standard), and legal tip-first ground impact.
    /// </summary>
    [Serializable]
    public class JavelinAerodynamicFlightSimulator
    {
        [Header("Javelin Specifications (IAAF 800g Men / 600g Women)")]
        public float javelinMassKg = 0.805f;
        public float javelinLengthMeters = 2.65f;
        public float cordGripDiameterMeters = 0.030f;
        public float centerOfGravityDistanceMeters = 0.95f; // Distance from tip

        [Header("Initial Release Parameters")]
        public float releaseSpeedMps = 31.5f;       // Elite release speed (28 - 34 m/s)
        public float releaseAngleDeg = 36.5f;       // Optimal release angle (34° - 38°)
        public float pitchAttitudeAngleDeg = 38.0f; // Javelin body angle relative to horizontal
        public float attackAngleDeg = 1.5f;         // Angle of attack alpha = pitch - releaseAngle
        public float spinRateRpm = 1800.0f;         // Gyroscopic axial stabilization spin

        [Header("Live Trajectory Output")]
        public Vector3 currentPosition = Vector3.zero;
        public Vector3 currentVelocity = Vector3.zero;
        public float currentPitchDeg = 0.0f;
        public float totalDistanceMeters = 0.0f;
        public float flightTimeSeconds = 0.0f;
        public bool hasLanded = false;
        public bool isValidTipFirstLanding = true;

        private const float AirDensity = 1.204f;
        private const float Gravity = 9.80665f;
        private const float ReferenceArea = 0.0125f; // Javelin projected cross-section area m^2

        /// <summary>
        /// Numerically integrates the 6-DOF aerodynamic trajectory of the javelin until ground impact.
        /// </summary>
        public float SimulateFullFlightTrajectory(float releaseHeightMeters = 1.95f, float windSpeedMps = 0.0f)
        {
            currentPosition = new Vector3(0.0f, releaseHeightMeters, 0.0f);
            float rad = releaseAngleDeg * Mathf.Deg2Rad;
            currentVelocity = new Vector3(0.0f, releaseSpeedMps * Mathf.Sin(rad), releaseSpeedMps * Mathf.Cos(rad));
            currentPitchDeg = pitchAttitudeAngleDeg;

            float dt = 0.01f;
            flightTimeSeconds = 0.0f;
            hasLanded = false;

            while (!hasLanded && flightTimeSeconds < 10.0f)
            {
                flightTimeSeconds += dt;

                // 1. Calculate relative velocity vector and velocity angle gamma
                Vector3 relativeVel = currentVelocity + new Vector3(0.0f, 0.0f, -windSpeedMps);
                float speed = relativeVel.magnitude;
                float velocityAngleDeg = Mathf.Atan2(currentVelocity.y, currentVelocity.z) * Mathf.Rad2Deg;

                // 2. Angle of Attack alpha = pitch - velocity angle
                attackAngleDeg = currentPitchDeg - velocityAngleDeg;

                // 3. Aerodynamic Coefficients: Cl(alpha) and Cd(alpha)
                float alphaRad = attackAngleDeg * Mathf.Deg2Rad;
                float cl = 1.45f * Mathf.Sin(2.0f * alphaRad);
                float cd = 0.08f + 1.25f * Mathf.Pow(Mathf.Sin(alphaRad), 2.0f);

                // 4. Aerodynamic Forces
                float dynamicPressure = 0.5f * AirDensity * Mathf.Pow(speed, 2.0f) * ReferenceArea;
                float liftForce = cl * dynamicPressure;
                float dragForce = cd * dynamicPressure;

                // 5. Pitch Moment (IAAF rule: Center of pressure behind CG causes nose-down pitching moment)
                float cm = -0.12f * Mathf.Sin(alphaRad);
                float pitchMoment = cm * dynamicPressure * javelinLengthMeters;
                float pitchAngularVelocityDeg = (pitchMoment / 0.42f) * dt * Mathf.Rad2Deg;
                currentPitchDeg += pitchAngularVelocityDeg;

                // 6. Net Force Vector and Acceleration
                Vector3 velDir = currentVelocity.normalized;
                Vector3 liftDir = Vector3.Cross(velDir, Vector3.right).normalized;

                Vector3 netForce = (liftDir * liftForce) - (velDir * dragForce) + (Vector3.down * javelinMassKg * Gravity);
                Vector3 acceleration = netForce / javelinMassKg;

                // 7. Euler-Chromer Integration
                currentVelocity += acceleration * dt;
                currentPosition += currentVelocity * dt;

                // 8. Ground Impact Detection
                if (currentPosition.y <= 0.0f)
                {
                    hasLanded = true;
                    totalDistanceMeters = currentPosition.z;

                    // Legal landing: javelin tip must strike ground before any other part (pitch < 0 or tip touches first)
                    isValidTipFirstLanding = (currentPitchDeg <= 5.0f);
                }
            }

            return totalDistanceMeters;
        }
    }
}
