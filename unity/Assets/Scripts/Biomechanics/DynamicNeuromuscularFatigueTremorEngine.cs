using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class NeuromuscularTremorDynamics
    {
        public float bloodLactateMmolL = 1.2f; // Resting baseline
        public float motorUnitDesynchronization01 = 0.0f; // Muscle coordination loss
        public float physiologicalTremorHz = 9.5f; // 8-12 Hz tremor oscillation
        public float microTremorDisplacementMm = 0.05f; // Limb quiver amplitude
        public float strideAsymmetryPercent = 0.0f; // Asymmetric ground contact
        public float sprintCadenceDropPercent = 0.0f; // Speed fade at final 20m
    }

    /// <summary>
    /// Master Dynamic Neuromuscular Fatigue, Lactate Acidosis & Tremor Simulation Engine.
    /// Simulates authentic human physiological breakdown during maximal anaerobic sprint exertion:
    /// calculates lactate accumulation up to 18.5 mmol/L, motor unit desynchronization,
    /// high-frequency micro-tremor limb oscillations (8-12 Hz), and terminal deceleration.
    /// </summary>
    public class DynamicNeuromuscularFatigueTremorEngine : MonoBehaviour
    {
        public static DynamicNeuromuscularFatigueTremorEngine Instance { get; private set; }

        [Header("Fatigue & Tremor Telemetry")]
        public NeuromuscularTremorDynamics activeFatigue = new NeuromuscularTremorDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public NeuromuscularTremorDynamics CalculateFatigueDynamics(
            float sprintTimeElapsedS,
            float currentExertionRate01,
            float athleteAnaerobicCapacity)
        {
            // Lactate curve progression:
            float lactateRate = Mathf.Pow(Mathf.Clamp01(sprintTimeElapsedS / 9.8f), 2.2f);
            activeFatigue.bloodLactateMmolL = Mathf.Lerp(1.2f, 18.5f, lactateRate * currentExertionRate01);

            // Motor unit desynchronization:
            activeFatigue.motorUnitDesynchronization01 = Mathf.Clamp01(lactateRate * 0.85f);
            activeFatigue.physiologicalTremorHz = Mathf.Lerp(8.2f, 11.8f, activeFatigue.motorUnitDesynchronization01);
            activeFatigue.microTremorDisplacementMm = Mathf.Lerp(0.05f, 4.2f, activeFatigue.motorUnitDesynchronization01);

            // Terminal cadence degradation & asymmetric step contact:
            if (sprintTimeElapsedS > 6.5f)
            {
                float decayFactor = (sprintTimeElapsedS - 6.5f) / 3.5f;
                activeFatigue.sprintCadenceDropPercent = Mathf.Lerp(0f, 6.8f, decayFactor);
                activeFatigue.strideAsymmetryPercent = Mathf.Lerp(0.5f, 4.5f, decayFactor);
            }
            else
            {
                activeFatigue.sprintCadenceDropPercent = 0.0f;
                activeFatigue.strideAsymmetryPercent = 0.5f;
            }

            Debug.Log($"[Neuromuscular Realism] 🧬 FYZIOLOGICKÉ PŘEKYSELENÍ A TŘES SVALŮ: Kyselina mléčná: {activeFatigue.bloodLactateMmolL:F1} mmol/L | Frekvence mikrotřesu: {activeFatigue.physiologicalTremorHz:F1} Hz ({activeFatigue.microTremorDisplacementMm:F2} mm) | Pokles frekvence kroků: -{activeFatigue.sprintCadenceDropPercent:F1}%!");
            return activeFatigue;
        }
    }
}
