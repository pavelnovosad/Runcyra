using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class TripleJumpPhasesRecord
    {
        public float approachSpeedMps = 10.45f; // Initial runway speed
        public float hopDistanceMeters = 6.42f; // 35-37% of total distance
        public float stepDistanceMeters = 5.48f; // 29-30% of total distance
        public float jumpDistanceMeters = 6.39f; // 33-35% of total distance
        public float totalTripleJumpDistanceMeters = 18.29f; // Jonathan Edwards WR benchmark
        public float peakStepGroundImpactForceNewtons = 6200.0f; // Over 6kN shock load!
    }

    /// <summary>
    /// Master Triple Jump 3-Phase Kinetic Energy Preservation Engine.
    /// Simulates hop-step-jump momentum preservation, ground shock resistance in the step phase,
    /// and final sand landing reach (World Athletics Rule TR30).
    /// </summary>
    public class TripleJumpThreePhaseKinematicsEngine : MonoBehaviour
    {
        public static TripleJumpThreePhaseKinematicsEngine Instance { get; private set; }

        [Header("Triple Jump Telemetry")]
        public TripleJumpPhasesRecord latestJump = new TripleJumpPhasesRecord();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TripleJumpPhasesRecord SimulateTripleJump(float approachSpeedMps, float legStiffness01)
        {
            latestJump.approachSpeedMps = approachSpeedMps;

            // Phase distribution based on elite biomechanical ratios
            float speedFactor = approachSpeedMps / 10.5f;
            latestJump.hopDistanceMeters = 6.42f * speedFactor;

            // Step phase depends heavily on leg stiffness to prevent knee buckling under 6kN
            float stepStiffnessRetention = Mathf.Lerp(0.82f, 1.02f, legStiffness01);
            latestJump.stepDistanceMeters = (5.48f * speedFactor) * stepStiffnessRetention;

            latestJump.jumpDistanceMeters = 6.39f * speedFactor;

            latestJump.totalTripleJumpDistanceMeters = latestJump.hopDistanceMeters + latestJump.stepDistanceMeters + latestJump.jumpDistanceMeters;
            latestJump.peakStepGroundImpactForceNewtons = 4500.0f + (approachSpeedMps * 165.0f);

            Debug.Log($"[TripleJump] 🦘 TROJSKOK: {latestJump.totalTripleJumpDistanceMeters:F2} m! (Hop: {latestJump.hopDistanceMeters:F2}m | Step: {latestJump.stepDistanceMeters:F2}m | Jump: {latestJump.jumpDistanceMeters:F2}m) | Rázová síla ve stepu: {latestJump.peakStepGroundImpactForceNewtons:F0} N!");
            return latestJump;
        }
    }
}
