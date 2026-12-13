using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Neuromuscular Motor Unit Recruitment & Force Development Engine.
    /// Implements Henneman's size principle for motor unit activation,
    /// rate of force development (RFD), and excitation-contraction coupling degradation.
    /// </summary>
    [Serializable]
    public class NeuromuscularFatigueEngine
    {
        [Header("Motor Unit Pool (Henneman's Size Principle)")]
        [Tooltip("Type I Slow-Twitch pool (Fatigue resistant, 0-30% MVC)")]
        [Range(0f, 1f)] public float typeIRecruitment = 0.0f;

        [Tooltip("Type IIa Fast-Twitch Oxidative pool (Intermediate, 30-75% MVC)")]
        [Range(0f, 1f)] public float typeIIaRecruitment = 0.0f;

        [Tooltip("Type IIx Fast-Twitch Glycolytic pool (High power, fast fatigue, 75-100% MVC)")]
        [Range(0f, 1f)] public float typeIIxRecruitment = 0.0f;

        [Header("Force Dynamics & RFD")]
        [Tooltip("Peak Maximum Voluntary Contraction (MVC) force in Newtons")]
        public float peakMvcForceNewtons = 4200.0f;

        [Tooltip("Rate of Force Development (RFD in N/s, elite sprinters achieve >15,000 N/s)")]
        public float instantaneousRfdNps = 0.0f;

        [Header("Electromyography (EMG) Characteristics")]
        public float emgRootMeanSquareMv = 0.0f;
        public float emgMeanPowerFrequencyHz = 115.0f; // Shifts from 125Hz down to 85Hz with fatigue

        private float _previousForceNewtons = 0.0f;

        /// <summary>
        /// Updates motor unit pool recruitment according to target neural drive (0.0 to 1.0).
        /// </summary>
        public float UpdateNeuralDrive(float neuralDrive01, float fatigueIndex01, float dt)
        {
            float drive = Mathf.Clamp01(neuralDrive01);

            // 1. Henneman's Size Principle:
            // Type I recruited first (0 to 0.35 drive)
            typeIRecruitment = Mathf.Clamp01(drive / 0.35f);

            // Type IIa recruited next (0.30 to 0.75 drive)
            typeIIaRecruitment = Mathf.Clamp01((drive - 0.30f) / 0.45f);

            // Type IIx recruited at maximal sprint efforts (0.70 to 1.0 drive)
            typeIIxRecruitment = Mathf.Clamp01((drive - 0.70f) / 0.30f);

            // 2. Compute Total Mechanical Muscle Force
            float typeIForce = typeIRecruitment * (peakMvcForceNewtons * 0.25f);
            float typeIIaForce = typeIIaRecruitment * (peakMvcForceNewtons * 0.45f) * (1.0f - fatigueIndex01 * 0.35f);
            float typeIIxForce = typeIIxRecruitment * (peakMvcForceNewtons * 0.30f) * (1.0f - fatigueIndex01 * 0.75f);

            float totalForce = typeIForce + typeIIaForce + typeIIxForce;

            // 3. Compute Rate of Force Development (RFD = dF / dt)
            if (dt > 0.0f)
            {
                instantaneousRfdNps = (totalForce - _previousForceNewtons) / dt;
            }
            _previousForceNewtons = totalForce;

            // 4. EMG Spectral Shift Modeling (Conduction velocity slowing)
            emgRootMeanSquareMv = Mathf.Lerp(0.1f, 2.8f, drive) * (1.0f + fatigueIndex01 * 0.2f);
            emgMeanPowerFrequencyHz = Mathf.Lerp(128.0f, 82.0f, fatigueIndex01);

            return totalForce;
        }
    }
}
