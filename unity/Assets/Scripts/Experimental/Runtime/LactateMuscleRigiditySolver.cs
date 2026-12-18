using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Physiological Blood Lactate Accumulation & Late-Race Muscle Rigidity Solver.
    /// Simulates anaerobic glycolysis byproducts (1.5 to 22.0 mmol/L blood lactate),
    /// terminal 20m speed decay, stride elongation loss, trunk backward tilt (2.5° to 6.8°),
    /// and shoulder girdle rigidity.
    /// </summary>
    public class LactateMuscleRigiditySolver : MonoBehaviour
    {
        [System.Serializable]
        public struct LactateAcidosisState
        {
            public float bloodLactateMmolPerL;   // 1.5 mmol/L (rest) to 20.0+ mmol/L (terminal burn)
            public float terminalSpeedDecayPct;  // 0% to -8.5% in final 20 meters
            public float trunkBackwardTiltDeg;   // 0.0° to 6.5° compensative lean
            public float shoulderTensionWeight01;// 0.0 to 1.0 rigidity
            public float strideFrequencyPenalty; // -0.05 to -0.35 Hz
            public string physiologicalDiagnosis;
        }

        /// <summary>
        /// Pure static calculation of blood lactate accumulation and mechanical rigidity.
        /// </summary>
        public static LactateAcidosisState CalculateLactateRigidity(
            float raceProgress01,
            float anaerobicConditioningPct = 85f,
            float currentVelocityMps = 11.2f)
        {
            // Lactate starts low (1.5 mmol/L) and spikes non-linearly after 60m (progress > 0.60)
            float intensityCurve = Mathf.Pow(Mathf.Clamp01(raceProgress01), 2.8f);
            float conditioningDamping = Mathf.Clamp(1.25f - (anaerobicConditioningPct / 100f * 0.35f), 0.75f, 1.30f);

            float lactate = 1.5f + (intensityCurve * 18.5f * conditioningDamping);

            // Rigidity onset occurs when lactate exceeds 12.0 mmol/L
            float excessLactate = Mathf.Max(0f, lactate - 12.0f);
            float rigidityFactor = Mathf.Clamp01(excessLactate / 8.0f);

            float speedDecay = rigidityFactor * 7.5f; // Up to 7.5% velocity drop
            float tilt = rigidityFactor * 5.8f;      // Up to 5.8° backward lean
            float tension = rigidityFactor * 0.92f;
            float spmPenalty = -rigidityFactor * 0.28f;

            string diag = lactate > 15.0f
                ? $"⚠️ SEVERE LACTATE ACIDOSIS: {lactate:F1} mmol/L | Speed Decay -{speedDecay:F1}% | Trunk Tilt +{tilt:F1}°"
                : $"Aerobic/Anaerobic Balance: {lactate:F1} mmol/L | Optimal Muscle Fluidity";

            return new LactateAcidosisState
            {
                bloodLactateMmolPerL = lactate,
                terminalSpeedDecayPct = speedDecay,
                trunkBackwardTiltDeg = tilt,
                shoulderTensionWeight01 = tension,
                strideFrequencyPenalty = spmPenalty,
                physiologicalDiagnosis = diag
            };
        }
    }
}
