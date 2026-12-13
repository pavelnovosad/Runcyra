using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Athlete Bio-Tree Morphology & Sprint Archetype Evolution Solver.
    /// Manages RPG morphological physique adaptation & biomechanical archetypes:
    /// - Fast-Twitch (Type IIx) vs Slow-Twitch fiber ratio tuning.
    /// - Muscular definition & vascularity rendering intensity.
    /// - Archetype specializations: Frequency (Coleman 4.8 Hz) vs Stride Length (Bolt 2.44m) vs Power Endurance (Lyles).
    /// </summary>
    public class AthleteBioTreeMorphologyEvolutionSolver : MonoBehaviour
    {
        public enum SprintArchetype
        {
            FrequencyCadenceSpecialist,  // 4.8 Hz cadence, explosive start
            StrideLengthLeverSpecialist, // 2.44m stride, long-lever top speed
            PowerEnduranceCurveSpecialist// High lactic tolerance, curve slingshot
        }

        [System.Serializable]
        public struct BioTreeState
        {
            public SprintArchetype archetype;
            public float fastTwitchTypeIIxRatioPct;// e.g. 78.0%
            public float muscularVascularity01;    // 0.0 to 0.95
            public float peakCadenceHz;            // 4.4 to 4.8 Hz
            public float averageStrideLengthMeters;// 2.15 to 2.44 m
            public string bioTreeReport;
        }

        /// <summary>
        /// Pure static calculation of bio-tree physique evolution.
        /// </summary>
        public static BioTreeState CalculateBioTree(
            SprintArchetype archetype,
            int bioSkillPointsAllocated)
        {
            int points = Mathf.Clamp(bioSkillPointsAllocated, 10, 50);
            float fastTwitch = 65.0f + ((points / 50.0f) * 15.0f); // Up to 80%
            float vascularity = 0.40f + ((points / 50.0f) * 0.55f); // Up to 0.95

            float cadence = archetype switch
            {
                SprintArchetype.FrequencyCadenceSpecialist => 4.80f,
                SprintArchetype.StrideLengthLeverSpecialist => 4.35f,
                SprintArchetype.PowerEnduranceCurveSpecialist => 4.55f,
                _ => 4.50f
            };

            float stride = archetype switch
            {
                SprintArchetype.FrequencyCadenceSpecialist => 2.20f,
                SprintArchetype.StrideLengthLeverSpecialist => 2.44f,
                SprintArchetype.PowerEnduranceCurveSpecialist => 2.32f,
                _ => 2.30f
            };

            string report = $"BIO-TREE EVOLUTION ({archetype}): Fast-Twitch: {fastTwitch:F0}% | Vascularity: {vascularity * 100:F0}% | Cadence: {cadence:F2} Hz | Stride: {stride:F2}m";

            return new BioTreeState
            {
                archetype = archetype,
                fastTwitchTypeIIxRatioPct = fastTwitch,
                muscularVascularity01 = vascularity,
                peakCadenceHz = cadence,
                averageStrideLengthMeters = stride,
                bioTreeReport = report
            };
        }
    }
}
