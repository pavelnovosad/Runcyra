using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Master Neuromuscular Motor Unit Recruitment & Electromyography (EMG) Engine.
    /// Simulates alpha-motoneuron firing frequencies (up to 140 Hz), Henneman's size principle,
    /// Fast-Twitch Type IIx fiber recruitment, and spinal reflex arc conduction latency (18ms).
    /// </summary>
    public class NeuromuscularMotorUnitEngine : MonoBehaviour
    {
        public static NeuromuscularMotorUnitEngine Instance { get; private set; }

        [Header("Neuromuscular Firing Telemetry")]
        public float alphaMotorNeuronFiringRateHz = 24.0f; // Baseline 24 Hz -> Max sprint 140 Hz
        public float emgRootMeanSquareMicrovolts = 450.0f; // Max ~2800 uV in Olympic sprinters
        public float spinalConductionVelocityMps = 112.0f; // Normal A-alpha fibers ~100-120 m/s
        public float synapticTransmissionLatencyMs = 1.4f;

        [Header("Motor Unit Fiber Pool Recruitment")]
        public float type1SlowTwitchRecruitmentPercent = 100.0f; // Oxidative postural
        public float type2aFastOxidativeRecruitmentPercent = 0.0f;
        public float type2xFastGlycolyticRecruitmentPercent = 0.0f; // Explosive power

        [Header("Neural Drive & Synchronization")]
        public float corticalDriveCommandPercent = 0.0f; // 0 to 100%
        public float motorUnitSynchronizationIndex = 0.88f; // High in elite sprinters

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void SetCorticalEffort(float effort01)
        {
            corticalDriveCommandPercent = Mathf.Clamp01(effort01) * 100.0f;

            // Henneman's Size Principle: Slow -> Fast IIa -> Fast IIx
            if (effort01 < 0.30f)
            {
                type1SlowTwitchRecruitmentPercent = effort01 / 0.30f * 100f;
                type2aFastOxidativeRecruitmentPercent = 0f;
                type2xFastGlycolyticRecruitmentPercent = 0f;
                alphaMotorNeuronFiringRateHz = 25f + (effort01 * 30f);
                emgRootMeanSquareMicrovolts = 300f + (effort01 * 600f);
            }
            else if (effort01 < 0.70f)
            {
                type1SlowTwitchRecruitmentPercent = 100f;
                type2aFastOxidativeRecruitmentPercent = (effort01 - 0.30f) / 0.40f * 100f;
                type2xFastGlycolyticRecruitmentPercent = 0f;
                alphaMotorNeuronFiringRateHz = 55f + ((effort01 - 0.30f) * 60f);
                emgRootMeanSquareMicrovolts = 900f + ((effort01 - 0.30f) * 1200f);
            }
            else
            {
                // Full Olympic Maximal Recruitment (All Type IIx fibers active)
                type1SlowTwitchRecruitmentPercent = 100f;
                type2aFastOxidativeRecruitmentPercent = 100f;
                type2xFastGlycolyticRecruitmentPercent = (effort01 - 0.70f) / 0.30f * 100f;
                alphaMotorNeuronFiringRateHz = 95f + ((effort01 - 0.70f) / 0.30f * 45f); // 140 Hz peak!
                emgRootMeanSquareMicrovolts = 1800f + ((effort01 - 0.70f) / 0.30f * 1050f); // 2850 uV!
            }
        }
    }
}
