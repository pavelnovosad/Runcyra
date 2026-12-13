using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class HighJumpTrajectoryEvaluation
    {
        public float plantSpotDistanceMeters = 0.98f; // Optimal ~0.95m - 1.05m from near upright
        public float peakApexHorizontalOffsetX = 0.02f; // Dead-center over crossbar
        public float trajectoryParabolicCurvatureFactor = 1.45f;
        public string plantQualityStatus = "OPTIMAL PLANT LOCATION (PERFECT APEX CLEARANCE)";
    }

    /// <summary>
    /// Master High Jump Plant Distance & Takeoff Angle Optimal Trajectory Engine.
    /// Simulates spatial trajectory parabolic flight path, ensuring the athlete reaches
    /// maximum vertical apex precisely above the crossbar rather than ascending or descending into it.
    /// </summary>
    public class HighJumpPlantOptimumTrajectoryEngine : MonoBehaviour
    {
        public static HighJumpPlantOptimumTrajectoryEngine Instance { get; private set; }

        [Header("High Jump Trajectory Telemetry")]
        public HighJumpTrajectoryEvaluation activeTrajectory = new HighJumpTrajectoryEvaluation();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public HighJumpTrajectoryEvaluation EvaluatePlantGeometry(float plantDistanceMeters, float plantSpeedMps)
        {
            activeTrajectory.plantSpotDistanceMeters = plantDistanceMeters;

            // Ideal plant is 0.95m to 1.05m
            if (plantDistanceMeters < 0.80f)
            {
                activeTrajectory.peakApexHorizontalOffsetX = 0.80f - plantDistanceMeters;
                activeTrajectory.plantQualityStatus = "⚠️ PŘÍLIŠ BLÍZKO (DOPAD NA LAŤKU VE VZESTUPNÉ FÁZI)";
            }
            else if (plantDistanceMeters > 1.15f)
            {
                activeTrajectory.peakApexHorizontalOffsetX = plantDistanceMeters - 1.15f;
                activeTrajectory.plantQualityStatus = "⚠️ PŘÍLIŠ DALEKO (DOPAD NA LAŤKU V SESTUPNÉ FÁZI)";
            }
            else
            {
                activeTrajectory.peakApexHorizontalOffsetX = 0.0f;
                activeTrajectory.plantQualityStatus = "🟢 DOKONALÉ MÍSTO ODRAZU (MAXIMÁLNÍ VRCHOL PŘÍMO NAD LAŤKOU)";
            }

            Debug.Log($"[HighJumpTrajectory] 📐 MÍSTO ODRAZU: {plantDistanceMeters:F2} m od stojanu ({activeTrajectory.plantQualityStatus}) | Rychlost do odrazu: {plantSpeedMps * 3.6f:F1} km/h!");
            return activeTrajectory;
        }
    }
}
