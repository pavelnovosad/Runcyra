using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    public enum SprintPhase
    {
        InBlocks,          // On your marks / Set position
        DriveAcceleration, // 0 - 15m (Low torso angle ~45°, powerful knee drive)
        UprightTransition, // 15 - 35m (Rising torso, expanding stride)
        MaximumVelocity,   // 35 - 65m (Max cadence ~4.8 Hz, upright 86°)
        SpeedMaintenance,  // 65 - 95m (Endurance form, arm pump)
        FinishLineDip      // 95 - 100m (Chest thrust over the line)
    }

    /// <summary>
    /// Master Biomechanical Sprint Kinematics & Form Director.
    /// Drives realistic procedural torso tilt, stride frequency, and ground contact time
    /// across all 5 standard Olympic sprint phases.
    /// </summary>
    public class SprintKinematicsDirector : MonoBehaviour
    {
        [Header("Kinematic Output")]
        public SprintPhase currentPhase = SprintPhase.InBlocks;
        public float currentTorsoAngleDegrees = 86f;
        public float currentStrideFrequencyHz = 0f;
        public float currentStrideLengthMeters = 0f;
        public float groundContactTimeMs = 0f;

        [Header("Athlete Transforms")]
        public Transform athleteRoot;
        public Transform spineTransform;
        public Transform chestTransform;

        /// <summary>
        /// Evaluate athlete kinematic form based on track distance covered.
        /// </summary>
        public void EvaluateKinematics(float distanceMeters, float speedMps)
        {
            if (distanceMeters <= 0.05f)
            {
                currentPhase = SprintPhase.InBlocks;
                currentTorsoAngleDegrees = 38f;
                currentStrideFrequencyHz = 0f;
                groundContactTimeMs = 0f;
            }
            else if (distanceMeters < 15f)
            {
                // Drive Phase: 0 - 15m
                currentPhase = SprintPhase.DriveAcceleration;
                float t = distanceMeters / 15f;
                currentTorsoAngleDegrees = Mathf.Lerp(42f, 65f, t);
                currentStrideFrequencyHz = Mathf.Lerp(3.2f, 4.4f, t);
                currentStrideLengthMeters = Mathf.Lerp(1.30f, 1.95f, t);
                groundContactTimeMs = Mathf.Lerp(145f, 105f, t);
            }
            else if (distanceMeters < 35f)
            {
                // Transition: 15 - 35m
                currentPhase = SprintPhase.UprightTransition;
                float t = (distanceMeters - 15f) / 20f;
                currentTorsoAngleDegrees = Mathf.Lerp(65f, 85f, t);
                currentStrideFrequencyHz = Mathf.Lerp(4.4f, 4.8f, t);
                currentStrideLengthMeters = Mathf.Lerp(1.95f, 2.35f, t);
                groundContactTimeMs = Mathf.Lerp(105f, 88f, t);
            }
            else if (distanceMeters < 65f)
            {
                // Max Velocity: 35 - 65m
                currentPhase = SprintPhase.MaximumVelocity;
                currentTorsoAngleDegrees = 86f;
                currentStrideFrequencyHz = 4.85f;
                currentStrideLengthMeters = 2.45f;
                groundContactTimeMs = 84f; // Elite Olympic contact time (<90ms)
            }
            else if (distanceMeters < 95f)
            {
                // Speed Maintenance: 65 - 95m
                currentPhase = SprintPhase.SpeedMaintenance;
                currentTorsoAngleDegrees = 85f;
                currentStrideFrequencyHz = 4.70f;
                currentStrideLengthMeters = 2.40f;
                groundContactTimeMs = 89f;
            }
            else
            {
                // Finish Line Dip: 95 - 100m
                currentPhase = SprintPhase.FinishLineDip;
                float t = Mathf.Clamp01((distanceMeters - 95f) / 5f);
                currentTorsoAngleDegrees = Mathf.Lerp(85f, 55f, t); // Forward chest dip
                groundContactTimeMs = 92f;
            }

            // Apply procedural spine tilt if bone available
            if (spineTransform != null)
            {
                float forwardLean = 90f - currentTorsoAngleDegrees;
                spineTransform.localRotation = Quaternion.Euler(forwardLean, 0f, 0f);
            }
        }
    }
}
