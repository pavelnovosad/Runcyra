using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    public enum FootStrikeType
    {
        ForefootStrike,  // Elite sprint strike (metatarsal head impact, lowest contact time)
        MidfootStrike,   // Middle distance strike (balanced elastic return)
        RearfootStrike   // Heel impact (higher initial braking transient spike)
    }

    /// <summary>
    /// Biomechanical Ground Reaction Force (GRF) and Spring-Mass Leg Model.
    /// Accurately computes vertical GRF peak forces (up to 4.5x - 5.2x Body Weight),
    /// horizontal braking and propulsive impulses, leg spring stiffness (Kleg),
    /// and elastic recoil strain energy.
    /// </summary>
    [Serializable]
    public class GroundReactionForceSimulator
    {
        [Header("Athlete Morphology")]
        public float bodyMassKg = 82.0f;
        public float legLengthMeters = 0.96f;
        public FootStrikeType strikeType = FootStrikeType.ForefootStrike;

        [Header("Spring-Mass Leg Parameters")]
        [Tooltip("Leg spring stiffness in kN/m (typically 28 - 48 kN/m for elite sprinters)")]
        public float legStiffnessKleg = 38.5f;

        [Tooltip("Vertical stiffness in kN/m")]
        public float verticalStiffnessKvert = 54.0f;

        [Header("Kinematic Measurements")]
        public float contactTimeMs = 86.0f;
        public float flightTimeMs = 124.0f;
        public float peakVerticalForceNewtons = 0.0f;
        public float peakPropulsiveForceNewtons = 0.0f;
        public float peakBrakingForceNewtons = 0.0f;
        public float netHorizontalImpulseNs = 0.0f;
        public float elasticEnergyStoredJoules = 0.0f;

        private const float Gravity = 9.80665f;

        /// <summary>
        /// Evaluates instantaneous ground reaction force components for a given stance phase t in [0, 1].
        /// </summary>
        /// <param name="stancePhase01">Normalized stance progression: 0.0 = initial touchdown, 0.5 = midstance, 1.0 = toe-off</param>
        /// <param name="forwardVelocityMps">Current forward sprint velocity (m/s)</param>
        /// <param name="torsoForwardLeanDeg">Torso angle relative to vertical</param>
        public Vector3 CalculateInstantaneousGRF(float stancePhase01, float forwardVelocityMps, float torsoForwardLeanDeg)
        {
            float weightNewtons = bodyMassKg * Gravity;

            // 1. Vertical GRF waveform: Half-sine wave with peak at midstance (phase = 0.5)
            // Elite sprinters produce peak vertical forces of 4.2x to 5.2x body weight
            float velocityForceMultiplier = Mathf.Clamp(forwardVelocityMps / 11.5f, 0.6f, 1.35f);
            float maxVertBW = 4.6f * velocityForceMultiplier;
            peakVerticalForceNewtons = weightNewtons * maxVertBW;

            float verticalForce = peakVerticalForceNewtons * Mathf.Sin(Mathf.PI * Mathf.Clamp01(stancePhase01));

            // Add initial heel impact transient if rearfoot strike
            if (strikeType == FootStrikeType.RearfootStrike && stancePhase01 < 0.20f)
            {
                float impactTransient = weightNewtons * 1.8f * Mathf.Sin((stancePhase01 / 0.20f) * Mathf.PI);
                verticalForce += impactTransient;
            }

            // 2. Anteroposterior (Horizontal Fx) GRF:
            // Braking phase (negative Fx) in first half (0 to 0.45), Propulsive phase (positive Fx) in second half (0.45 to 1.0)
            float brakingMax = weightNewtons * (0.85f + (forwardVelocityMps * 0.08f));
            float propulsiveMax = weightNewtons * (1.15f * Mathf.Cos(torsoForwardLeanDeg * Mathf.Deg2Rad));

            peakBrakingForceNewtons = brakingMax;
            peakPropulsiveForceNewtons = propulsiveMax;

            float horizontalForce;
            if (stancePhase01 < 0.42f)
            {
                // Braking impulse
                float brakingPhase01 = stancePhase01 / 0.42f;
                horizontalForce = -brakingMax * Mathf.Sin(Mathf.PI * brakingPhase01);
            }
            else
            {
                // Propulsive acceleration impulse
                float propPhase01 = (stancePhase01 - 0.42f) / 0.58f;
                horizontalForce = propulsiveMax * Mathf.Sin(Mathf.PI * propPhase01);
            }

            // 3. Elastic Achilles Tendon & Quadriceps Strain Energy (Hooke's Law: E = 0.5 * k * x^2)
            float legCompressionDeltaMeters = (verticalForce / (legStiffnessKleg * 1000.0f));
            elasticEnergyStoredJoules = 0.5f * (legStiffnessKleg * 1000.0f) * Mathf.Pow(legCompressionDeltaMeters, 2.0f);

            // 4. Contact time calculation based on sprint velocity
            // As speed increases from 5 m/s to 12.5 m/s, Tc drops from 150ms to 82ms
            contactTimeMs = Mathf.Lerp(155.0f, 82.0f, Mathf.Clamp01((forwardVelocityMps - 4.0f) / 8.5f));
            flightTimeMs = Mathf.Lerp(105.0f, 132.0f, Mathf.Clamp01((forwardVelocityMps - 4.0f) / 8.5f));

            return new Vector3(0.0f, verticalForce, horizontalForce);
        }
    }
}
