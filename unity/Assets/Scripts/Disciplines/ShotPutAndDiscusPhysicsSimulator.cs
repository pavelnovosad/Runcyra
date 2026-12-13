using System;
using UnityEngine;

namespace RunCyra.Disciplines
{
    public enum ShotPutTechnique
    {
        RotationalSpin, // Modern elite technique (Ryan Crouser style - max rotational torque)
        LinearGlide     // Classic linear glide (Randy Barnes style - linear acceleration across circle)
    }

    /// <summary>
    /// Biomechanical and Ballistic Physics Simulator for Shot Put and Discus Throw.
    /// Simulates projectile kinematics, release angle optimization, gyroscopic spin stability,
    /// and aerodynamic crosswind lift forces.
    /// </summary>
    [Serializable]
    public class ShotPutAndDiscusPhysicsSimulator
    {
        [Header("Shot Put Specifications (IAAF 7.26kg Men / 4.0kg Women)")]
        public float shotMassKg = 7.260f;
        public float shotDiameterMeters = 0.125f;
        public ShotPutTechnique shotTechnique = ShotPutTechnique.RotationalSpin;

        [Header("Discus Specifications (IAAF 2.0kg Men / 1.0kg Women)")]
        public float discusMassKg = 2.005f;
        public float discusDiameterMeters = 0.220f;
        public float discusThicknessMeters = 0.044f;

        private const float Gravity = 9.80665f;
        private const float AirDensity = 1.204f;

        /// <summary>
        /// Simulates Shot Put throw trajectory.
        /// Range equation with release height:
        /// R = (v^2 / g) * cos(theta) * (sin(theta) + sqrt(sin^2(theta) + 2*g*h / v^2))
        /// </summary>
        /// <param name="releaseSpeedMps">Release speed in m/s (elite ~13.8 - 15.2 m/s)</param>
        /// <param name="releaseAngleDeg">Release angle in degrees (optimal ~36° - 38°)</param>
        /// <param name="releaseHeightMeters">Shoulder/hand release height in meters (~2.10 - 2.30m)</param>
        public float SimulateShotPutThrow(float releaseSpeedMps, float releaseAngleDeg, float releaseHeightMeters = 2.18f)
        {
            float v = releaseSpeedMps;
            float thetaRad = releaseAngleDeg * Mathf.Deg2Rad;
            float h = releaseHeightMeters;

            // Theoretical optimal release angle for shot put is lower than 45° because h > 0:
            // theta_opt = arcsin( 1 / sqrt(2 + 2*g*h / v^2) )
            float sinTheta = Mathf.Sin(thetaRad);
            float cosTheta = Mathf.Cos(thetaRad);

            float rootTerm = Mathf.Sqrt(Mathf.Pow(sinTheta, 2.0f) + (2.0f * Gravity * h / Mathf.Pow(v, 2.0f)));
            float distanceMeters = (Mathf.Pow(v, 2.0f) / Gravity) * cosTheta * (sinTheta + rootTerm);

            // Rotational technique adds ~2-4% additional tangential torque transfer
            if (shotTechnique == ShotPutTechnique.RotationalSpin)
            {
                distanceMeters *= 1.025f;
            }

            return distanceMeters;
        }

        /// <summary>
        /// Simulates Discus Throw aerodynamic flight with gyroscopic spin and crosswind lift.
        /// </summary>
        /// <param name="releaseSpeedMps">Release speed in m/s (elite ~25.5 - 28.5 m/s)</param>
        /// <param name="releaseAngleDeg">Trajectory angle (optimal ~34° - 37°)</param>
        /// <param name="tiltAngleDeg">Discus plane attitude angle</param>
        /// <param name="headwindSpeedMps">Headwind speed in m/s (discus gains significant lift from headwind)</param>
        public float SimulateDiscusThrow(float releaseSpeedMps, float releaseAngleDeg, float tiltAngleDeg, float headwindSpeedMps = 0.0f)
        {
            Vector3 pos = new Vector3(0.0f, 1.85f, 0.0f);
            float rad = releaseAngleDeg * Mathf.Deg2Rad;
            Vector3 vel = new Vector3(0.0f, releaseSpeedMps * Mathf.Sin(rad), releaseSpeedMps * Mathf.Cos(rad));
            float pitchDeg = tiltAngleDeg;

            float dt = 0.01f;
            float time = 0.0f;
            float area = Mathf.PI * Mathf.Pow(discusDiameterMeters / 2.0f, 2.0f);

            while (pos.y > 0.0f && time < 10.0f)
            {
                time += dt;

                Vector3 relVel = vel + new Vector3(0.0f, 0.0f, -headwindSpeedMps);
                float speed = relVel.magnitude;
                float velAngleDeg = Mathf.Atan2(vel.y, vel.z) * Mathf.Rad2Deg;

                // Angle of attack
                float alphaDeg = pitchDeg - velAngleDeg;
                float alphaRad = alphaDeg * Mathf.Deg2Rad;

                // Discus aerodynamic lift & drag polars
                float cl = 0.95f * Mathf.Sin(2.0f * alphaRad);
                float cd = 0.06f + 1.10f * Mathf.Pow(Mathf.Sin(alphaRad), 2.0f);

                float dynPressure = 0.5f * AirDensity * Mathf.Pow(speed, 2.0f) * area;
                float lift = cl * dynPressure;
                float drag = cd * dynPressure;

                Vector3 velDir = vel.normalized;
                Vector3 liftDir = Vector3.Cross(velDir, Vector3.right).normalized;

                Vector3 netForce = (liftDir * lift) - (velDir * drag) + (Vector3.down * discusMassKg * Gravity);
                Vector3 acc = netForce / discusMassKg;

                vel += acc * dt;
                pos += vel * dt;
            }

            return pos.z;
        }
    }
}
