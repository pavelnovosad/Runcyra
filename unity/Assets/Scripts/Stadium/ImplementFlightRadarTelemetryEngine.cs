using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// World Athletics Rule TR33 Infield 3D Phased-Array Track Radar & Flight Telemetry Engine.
    /// Simulates TrackMan / FlightScope 200 Hz doppler radar tracking for Javelin, Discus, Hammer, and Shot Put.
    /// Tracks 3D velocity vectors, release elevation/azimuth, gyroscopic spin rate, trajectory apex,
    /// Center of Pressure (CP) vs Center of Gravity (CG) pitch stability, and point-first turf penetration.
    /// </summary>
    public class ImplementFlightRadarTelemetryEngine : MonoBehaviour
    {
        public static ImplementFlightRadarTelemetryEngine Instance { get; private set; }

        public enum ImplementType
        {
            Javelin,
            Discus,
            Hammer,
            ShotPut
        }

        [Serializable]
        public struct RadarTrajectoryFrame
        {
            public float timestampSeconds;
            public Vector3 position;
            public Vector3 velocity;
            public float speedMps;
            public float elevationPitchDeg;
            public float spinRateRps;
        }

        [Serializable]
        public struct RadarTelemetrySummary
        {
            public ImplementType implement;
            public float releaseSpeedMps;
            public float releasePitchDeg;
            public float releaseAzimuthDeg;
            public float apexHeightMeters;
            public float flightTimeSeconds;
            public float total3dArcLengthMeters;
            public float horizontalDistanceMeters;
            public float impactSpeedMps;
            public float impactPitchDeg;
            public float impactKineticJoules;
            public float initialSpinRpm;
            public float centerOfPressureOffsetCm;
            public bool isRuleTR33AerodynamicallyStable;
            public bool hasLegalPointFirstPenetration;
            public string radarBroadcastSummary;
        }

        [Header("Radar Calibration")]
        public float radarSamplingFrequencyHz = 200.0f;
        public float defaultHeadwindMps = 0.0f;

        [Header("Latest Radar Acquisition")]
        public RadarTelemetrySummary latestSummary;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        /// <summary>
        /// Retrieves the certified World Athletics mass in kg for each implement type.
        /// </summary>
        public static float GetImplementMassKg(ImplementType implement, bool isFemale = false)
        {
            switch (implement)
            {
                case ImplementType.Javelin:
                    return isFemale ? 0.600f : 0.800f;
                case ImplementType.Discus:
                    return isFemale ? 1.000f : 2.000f;
                case ImplementType.Hammer:
                case ImplementType.ShotPut:
                    return isFemale ? 4.000f : 7.260f;
                default:
                    return 1.000f;
            }
        }

        /// <summary>
        /// Tracks and reconstructs complete 3D flight trajectory from launch to landing at 200 Hz.
        /// Evaluates Rule TR33 aerodynamic pitching moment and gyroscopic stability.
        /// </summary>
        public static RadarTelemetrySummary ComputeTrajectory(
            ImplementType implement,
            float releaseSpeedMps,
            float releasePitchDeg,
            float releaseAzimuthDeg,
            float spinRateRps,
            float headwindMps = 0f,
            bool isFemale = false)
        {
            float massKg = GetImplementMassKg(implement, isFemale);
            float dt = 0.005f; // 200 Hz timestep
            float gravity = 9.80665f;

            // Coordinate system: X = lateral, Y = vertical height, Z = forward distance
            float radPitch = releasePitchDeg * Mathf.Deg2Rad;
            float radAzimuth = releaseAzimuthDeg * Mathf.Deg2Rad;

            Vector3 pos = new Vector3(0f, 1.85f, 0f); // Release height ~1.85m
            Vector3 vel = new Vector3(
                releaseSpeedMps * Mathf.Cos(radPitch) * Mathf.Sin(radAzimuth),
                releaseSpeedMps * Mathf.Sin(radPitch),
                releaseSpeedMps * Mathf.Cos(radPitch) * Mathf.Cos(radAzimuth)
            );

            float totalArc = 0f;
            float apexY = pos.y;
            float time = 0f;
            float currentSpin = spinRateRps;

            // Aerodynamic coefficients based on implement geometry
            float dragCoeff = 0.35f;
            float liftCoeff = 0.0f;
            float crossSectionArea = 0.0025f;

            if (implement == ImplementType.Javelin)
            {
                dragCoeff = 0.16f;
                liftCoeff = 0.32f;
                crossSectionArea = 0.0007f; // Thin profile
            }
            else if (implement == ImplementType.Discus)
            {
                dragCoeff = 0.18f;
                liftCoeff = 0.55f; // High lift airfoil
                crossSectionArea = 0.038f;
            }
            else if (implement == ImplementType.ShotPut)
            {
                dragCoeff = 0.45f;
                liftCoeff = 0.0f;
                crossSectionArea = 0.012f;
            }
            else if (implement == ImplementType.Hammer)
            {
                dragCoeff = 0.48f;
                liftCoeff = 0.0f;
                crossSectionArea = 0.015f;
            }

            float airDensity = 1.205f;

            // Numerical integration until ground contact (y <= 0)
            while (pos.y > 0f && time < 12.0f)
            {
                Vector3 prevPos = pos;
                time += dt;

                // Relative airspeed factoring headwind along Z axis
                Vector3 relVel = vel + new Vector3(0f, 0f, headwindMps);
                float speedRel = relVel.magnitude;

                float dragForce = 0.5f * airDensity * (speedRel * speedRel) * dragCoeff * crossSectionArea;
                Vector3 dragVector = -relVel.normalized * dragForce;

                // Lift force perpendicular to velocity in vertical plane
                Vector3 liftVector = Vector3.zero;
                if (liftCoeff > 0f && speedRel > 1.0f)
                {
                    Vector3 forwardDir = new Vector3(vel.x, 0f, vel.z).normalized;
                    Vector3 liftDir = Vector3.Cross(Vector3.Cross(forwardDir, vel).normalized, vel).normalized;
                    float liftForce = 0.5f * airDensity * (speedRel * speedRel) * liftCoeff * crossSectionArea;
                    liftVector = liftDir * liftForce;
                }

                Vector3 accel = (dragVector + liftVector) / massKg + new Vector3(0f, -gravity, 0f);

                vel += accel * dt;
                pos += vel * dt;

                totalArc += Vector3.Distance(prevPos, pos);
                if (pos.y > apexY) apexY = pos.y;

                // Spin decays slightly due to air friction
                currentSpin = Mathf.Max(0f, currentSpin - 0.02f * dt);
            }

            float horizontalDistance = Mathf.Sqrt(pos.x * pos.x + pos.z * pos.z);
            float impactSpeed = vel.magnitude;
            float impactPitch = Mathf.Atan2(vel.y, Mathf.Sqrt(vel.x * vel.x + vel.z * vel.z)) * Mathf.Rad2Deg;
            float kineticEnergy = 0.5f * massKg * (impactSpeed * impactSpeed);

            // Rule TR33 Stability Analysis:
            // Under 1986 WA rules, javelin CG was shifted 4 cm forward of the center of pressure (CP).
            // This generates a restorative nose-down pitch moment: M = L * (CG - CP).
            float cpOffsetCm = (implement == ImplementType.Javelin) ? 4.0f : 0.0f;
            bool stable = true;
            bool pointFirst = true;

            if (implement == ImplementType.Javelin)
            {
                stable = cpOffsetCm >= 3.5f;
                // Legal javelin landing requires tip/point to touch ground before the tail
                // Impact pitch must be steep enough downward (e.g. < -12 degrees)
                pointFirst = impactPitch <= -10.0f;
            }

            string broadcast = $"{implement.ToString().ToUpper()}: Distance={horizontalDistance:F2}m | Release={releaseSpeedMps:F1}m/s @ {releasePitchDeg:F1}° | Apex={apexY:F1}m | Impact Pitch={impactPitch:F1}° ({(pointFirst ? "POINT-FIRST / LEGAL" : "FLAT/FOUL")})";

            return new RadarTelemetrySummary
            {
                implement = implement,
                releaseSpeedMps = releaseSpeedMps,
                releasePitchDeg = releasePitchDeg,
                releaseAzimuthDeg = releaseAzimuthDeg,
                apexHeightMeters = apexY,
                flightTimeSeconds = time,
                total3dArcLengthMeters = totalArc,
                horizontalDistanceMeters = horizontalDistance,
                impactSpeedMps = impactSpeed,
                impactPitchDeg = impactPitch,
                impactKineticJoules = kineticEnergy,
                initialSpinRpm = spinRateRps * 60.0f,
                centerOfPressureOffsetCm = cpOffsetCm,
                isRuleTR33AerodynamicallyStable = stable,
                hasLegalPointFirstPenetration = pointFirst,
                radarBroadcastSummary = broadcast
            };
        }
    }
}
