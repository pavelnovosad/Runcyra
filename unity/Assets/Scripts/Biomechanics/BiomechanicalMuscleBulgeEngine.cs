using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Master AAAA Biomechanical Muscle Bulging and Tissue Deformation Engine.
    /// Simulates dynamic physical contraction, lateral expansion (Poisson's ratio),
    /// and impact shockwave jiggle across quadriceps, hamstrings, glutes, and calves.
    /// </summary>
    public class BiomechanicalMuscleBulgeEngine : MonoBehaviour
    {
        public static BiomechanicalMuscleBulgeEngine Instance { get; private set; }

        [Header("Dynamic Muscle Flexion & Bulge Factors")]
        [Range(0f, 1f)] public float quadricepsFlexPercent = 0.0f;
        [Range(0f, 1f)] public float hamstringsFlexPercent = 0.0f;
        [Range(0f, 1f)] public float gastrocnemiusCalfFlexPercent = 0.0f;
        [Range(0f, 1f)] public float gluteusMaximusFlexPercent = 0.0f;

        [Header("Ground Reaction Shockwave (Impact Force Fz)")]
        public float peakImpactForceNewtons = 0.0f; // Up to 4500 N during foot strike
        public float tissueJiggleDampeningFrequency = 14.5f; // Hz natural tissue oscillation
        public float currentTissueOscillationAmplitude = 0.0f;

        [Header("Target Muscle Renderers / Bones")]
        public Transform leftThighBone;
        public Transform rightThighBone;
        public Transform leftCalfBone;
        public Transform rightCalfBone;

        private Vector3 _baseThighScale = Vector3.one;
        private Vector3 _baseCalfScale = Vector3.one;
        private float _jigglePhase = 0.0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            if (leftThighBone != null) _baseThighScale = leftThighBone.localScale;
            if (leftCalfBone != null) _baseCalfScale = leftCalfBone.localScale;
        }

        private void Update()
        {
            // Decay impact shockwave
            if (currentTissueOscillationAmplitude > 0.001f)
            {
                _jigglePhase += Time.deltaTime * tissueJiggleDampeningFrequency * Mathf.PI * 2f;
                currentTissueOscillationAmplitude = Mathf.Lerp(currentTissueOscillationAmplitude, 0.0f, Time.deltaTime * 8.0f);
            }
            else
            {
                currentTissueOscillationAmplitude = 0.0f;
                _jigglePhase = 0.0f;
            }

            ApplyMuscleBulgeTransforms();
        }

        /// <summary>
        /// Triggered on every foot strike collision with the Mondo tartan track.
        /// </summary>
        public void OnGroundContactImpact(float footStrikeVelocityMps, float athleteMassKg = 82.0f)
        {
            // Fz = m * a_impact (approx 4.5 - 5.0x body weight in sprinters)
            peakImpactForceNewtons = athleteMassKg * 9.81f * 4.8f;
            currentTissueOscillationAmplitude = 0.085f; // 8.5% lateral tissue displacement
            quadricepsFlexPercent = 1.0f;
            gastrocnemiusCalfFlexPercent = 0.95f;
            gluteusMaximusFlexPercent = 0.90f;
        }

        public void SetCadencePhaseFlex(float gaitPhase01)
        {
            // Gait Phase: 0.0 - 0.3 (Stance/Push-off), 0.3 - 0.7 (Swing/Recovery), 0.7 - 1.0 (Pre-activation)
            if (gaitPhase01 < 0.35f)
            {
                // Explosive propulsion extension
                quadricepsFlexPercent = Mathf.Sin(gaitPhase01 / 0.35f * Mathf.PI);
                gastrocnemiusCalfFlexPercent = Mathf.Sin(gaitPhase01 / 0.35f * Mathf.PI);
                hamstringsFlexPercent = 0.25f;
            }
            else if (gaitPhase01 < 0.75f)
            {
                // Knee flexion / heel recovery to buttock
                quadricepsFlexPercent = 0.15f;
                hamstringsFlexPercent = Mathf.Sin((gaitPhase01 - 0.35f) / 0.40f * Mathf.PI);
                gastrocnemiusCalfFlexPercent = 0.20f;
            }
            else
            {
                // Front-side knee drive & foot preparation
                quadricepsFlexPercent = 0.75f;
                hamstringsFlexPercent = 0.45f;
                gastrocnemiusCalfFlexPercent = 0.60f;
            }
        }

        private void ApplyMuscleBulgeTransforms()
        {
            float jiggleOffset = Mathf.Sin(_jigglePhase) * currentTissueOscillationAmplitude;

            // Lateral bulge expansion (X/Z scale increase, Y length contraction)
            float thighBulge = (quadricepsFlexPercent * 0.14f) + jiggleOffset;
            float calfBulge = (gastrocnemiusCalfFlexPercent * 0.12f) + (jiggleOffset * 0.8f);

            Vector3 dynamicThighScale = new Vector3(
                _baseThighScale.x * (1.0f + thighBulge),
                _baseThighScale.y * (1.0f - (thighBulge * 0.4f)), // Isovolumetric conservation
                _baseThighScale.z * (1.0f + thighBulge)
            );

            Vector3 dynamicCalfScale = new Vector3(
                _baseCalfScale.x * (1.0f + calfBulge),
                _baseCalfScale.y * (1.0f - (calfBulge * 0.35f)),
                _baseCalfScale.z * (1.0f + calfBulge)
            );

            if (leftThighBone != null) leftThighBone.localScale = dynamicThighScale;
            if (rightThighBone != null) rightThighBone.localScale = dynamicThighScale;
            if (leftCalfBone != null) leftCalfBone.localScale = dynamicCalfScale;
            if (rightCalfBone != null) rightCalfBone.localScale = dynamicCalfScale;
        }
    }
}
