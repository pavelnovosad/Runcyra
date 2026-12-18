using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Achilles Tendon Elastic Energy Recoil & Stretch-Shortening Cycle (SSC) Solver.
    /// Simulates biological spring mechanics (E = 0.5 * k * dx^2, stiffness k = 32 to 48 kN/m),
    /// Reactive Strength Index (RSI), and metabolic energy conservation (+18% to +35%) during high-speed sprint contact.
    /// </summary>
    public class AchillesTendonElasticRecoilSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct TendonRecoilState
        {
            public float tendonStiffnessKiloNewtonsPerM;// 34.0 to 46.0 kN/m
            public float elasticEnergyStoredJoules;     // 15.0 to 38.0 Joules per step
            public float reactiveStrengthIndex;         // RSI: 1.8 to 3.4
            public float metabolicEnergySavingsPct;     // +18.0% to +35.0%
            public float tendonStretchDisplacementMm;   // 6.0mm to 14.5mm
            public string biomechanicalAnalysis;
        }

        /// <summary>
        /// Pure static calculation of Achilles tendon spring mechanics.
        /// </summary>
        public static TendonRecoilState CalculateTendonRecoil(
            float athleteMassKg,
            float groundContactTimeMs,
            float tendonConditioningPct = 85f)
        {
            // Tendon stiffness scales with conditioning
            float stiffness = Mathf.Lerp(32f, 48f, tendonConditioningPct / 100f); // in kN/m

            // Shorter ground contact times load the tendon with higher peak force
            float gctSec = Mathf.Clamp(groundContactTimeMs / 1000f, 0.080f, 0.160f);
            float peakForceKn = (athleteMassKg * 9.81f * 4.2f) / 1000f; // ~3.5 to 4.5 kN peak vertical force

            // dx = F / k
            float displacementMeters = (peakForceKn / stiffness);
            float displacementMm = displacementMeters * 1000f;

            // E = 0.5 * k * dx^2 (stiffness in N/m, dx in m)
            float energyJoules = 0.5f * (stiffness * 1000f) * (displacementMeters * displacementMeters);

            // RSI = Jump Flight / GCT (approx 0.32s flight / GCT)
            float rsi = 0.32f / gctSec;

            // Metabolic savings scale directly with energy returned
            float savings = Mathf.Clamp(energyJoules * 0.95f, 15f, 36f);

            string diag = $"Achilles Spring: k={stiffness:F1} kN/m | Energy={energyJoules:F1} J | RSI={rsi:F2} | Metabolic Save +{savings:F1}%";

            return new TendonRecoilState
            {
                tendonStiffnessKiloNewtonsPerM = stiffness,
                elasticEnergyStoredJoules = energyJoules,
                reactiveStrengthIndex = rsi,
                metabolicEnergySavingsPct = savings,
                tendonStretchDisplacementMm = displacementMm,
                biomechanicalAnalysis = diag
            };
        }
    }
}
