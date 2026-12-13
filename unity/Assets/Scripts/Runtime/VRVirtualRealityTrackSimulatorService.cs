using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA VR Virtual Reality Track Visualization & Neural Rehearsal Simulator Service.
    /// Simulates team HQ high-fidelity VR neural headsets: Pacing visualization in blind outer lanes (Lane 8),
    /// virtual acclimation to hostile 80,000-spectator noise, and +12% execution confidence boost.
    /// </summary>
    public class VRVirtualRealityTrackSimulatorService : MonoBehaviour
    {
        public enum VRSimulationScenario
        {
            Lane8_BlindStaggerPacing,
            HostileCrowd80kDecibelImmersion,
            HeavyRainPhotoFinishClutch
        }

        [System.Serializable]
        public struct VRRehearsalSessionReport
        {
            public VRSimulationScenario scenarioType;
            public int sessionDurationMinutes;
            public float executionConfidenceBoostPct; // +6.0% to +14.0%
            public float preRaceAnxietyReductionPct;  // -10.0% to -25.0%
            public float neuralPacingAccuracy01;     // 0.94 to 0.99
            public string simulationOutcomeSummary;
        }

        /// <summary>
        /// Pure static calculation of VR neural rehearsal training benefits.
        /// </summary>
        public static VRRehearsalSessionReport ConductVRSession(
            VRSimulationScenario scenario,
            int minutes = 20)
        {
            float confidence = Mathf.Clamp(minutes * 0.6f, 6.0f, 15.0f);
            float anxietyReduction = Mathf.Clamp(minutes * 1.1f, 10.0f, 25.0f);
            float accuracy = 0.95f + (minutes / 60f) * 0.04f;

            string desc = $"VR SIMULATION [{scenario}]: {minutes} Mins Immersion | Confidence: +{confidence:F1}% | Anxiety: -{anxietyReduction:F1}% (Neural Pacing: {accuracy * 100:F1}%)";

            return new VRRehearsalSessionReport
            {
                scenarioType = scenario,
                sessionDurationMinutes = minutes,
                executionConfidenceBoostPct = confidence,
                preRaceAnxietyReductionPct = anxietyReduction,
                neuralPacingAccuracy01 = accuracy,
                simulationOutcomeSummary = desc
            };
        }
    }
}
