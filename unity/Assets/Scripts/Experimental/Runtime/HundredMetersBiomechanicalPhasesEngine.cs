using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 100m Sprint 6-Phase Biomechanical Acceleration & Torso Dip Engine.
    /// Simulates Usain Bolt 9.58s WR / Christian Coleman 60m / Noah Lyles top-speed mechanics:
    /// Phase 1 Reaction, Phase 2 Drive & 45° Torso Line (0-30m), Phase 3 Upright Transition (30-50m),
    /// Phase 4 Peak Max Velocity 12.3 m/s (50-70m), Phase 5 Speed Maintenance (70-90m), Phase 6 Torso Lean Finish (90-100m).
    /// </summary>
    public class HundredMetersBiomechanicalPhasesEngine : MonoBehaviour
    {
        public enum SprintPhase100m
        {
            Phase1_ReactionAndBlockClearance,   // 0m (0.120s)
            Phase2_LowDriveAngle45Deg,         // 0-30m
            Phase3_TransitionToUpright,        // 30-50m
            Phase4_MaximumVelocityApex,        // 50-70m (12.35 m/s)
            Phase5_SpeedMaintenanceDecelResist,// 70-90m
            Phase6_TorsoDipFinishLine          // 90-100m
        }

        [System.Serializable]
        public struct Sprint100mTelemetrySnapshot
        {
            public SprintPhase100m currentPhase;
            public float distanceCoveredMeters;  // 0.0 to 100.0m
            public float instantaneousSpeedMps;  // 0.0 to 12.35 m/s (44.46 km/h)
            public float torsoAngleDegFromGround;// 42° (drive) to 88° (upright) to 68° (finish dip)
            public float forwardLeanAngleDeg;    // 90° - torsoAngleDegFromGround (48° down to 2° upright, +22° dip)
            public float stepCadenceHertz;       // 3.8 to 4.9 steps/sec
            public float strideLengthMeters;     // 1.10m to 2.44m
            public float contactTimeSec;         // 0.130s down to 0.080s
            public float verticalForceKn;        // 3.2 to 4.3 kN
            public float armSweepAngleDeg;       // Arm drive angle (-75° in dip)
            public string phaseCoachingNote;
        }

        /// <summary>
        /// Pure static calculation of 100m sprint phase progression and biomechanical angles.
        /// </summary>
        public static Sprint100mTelemetrySnapshot Evaluate100mPhase(
            float distanceMeters,
            float maxSpeedCapacityMps = 12.35f)
        {
            float d = Mathf.Clamp(distanceMeters, 0.0f, 100.0f);
            SprintPhase100m phase;
            float speed;
            float torsoAngle;
            float cadence;
            float strideLen;
            float contactTime;
            float verticalForce;
            float armSweep = 0f;
            string note;

            if (d < 5.0f)
            {
                phase = SprintPhase100m.Phase1_ReactionAndBlockClearance;
                speed = 5.2f;
                torsoAngle = 42.0f; // Low aggressive shin-torso angle
                cadence = 4.2f;
                strideLen = 1.15f;
                contactTime = 0.130f;
                verticalForce = 3.2f;
                note = "BLOCK CLEARANCE: Low triple-extension drive out of the blocks.";
            }
            else if (d < 30.0f)
            {
                phase = SprintPhase100m.Phase2_LowDriveAngle45Deg;
                float t = (d - 5f) / 25f;
                speed = Mathf.Lerp(5.2f, 10.8f, t);
                torsoAngle = Mathf.Lerp(42.0f, 65.0f, t);
                cadence = Mathf.Lerp(4.2f, 4.6f, t);
                strideLen = Mathf.Lerp(1.20f, 2.10f, t);
                contactTime = Mathf.Lerp(0.125f, 0.095f, t);
                verticalForce = Mathf.Lerp(3.2f, 3.8f, t);
                note = "DRIVE PHASE (0-30m): Pushing the ground behind, head down, building momentum.";
            }
            else if (d < 50.0f)
            {
                phase = SprintPhase100m.Phase3_TransitionToUpright;
                float t = (d - 30f) / 20f;
                speed = Mathf.Lerp(10.8f, maxSpeedCapacityMps, t);
                torsoAngle = Mathf.Lerp(65.0f, 88.0f, t);
                cadence = Mathf.Lerp(4.6f, 4.85f, t);
                strideLen = Mathf.Lerp(2.10f, 2.38f, t);
                contactTime = Mathf.Lerp(0.095f, 0.082f, t);
                verticalForce = Mathf.Lerp(3.8f, 4.2f, t);
                note = "TRANSITION (30-50m): Seamlessly rising to tall upright posture with high knee lift.";
            }
            else if (d < 70.0f)
            {
                phase = SprintPhase100m.Phase4_MaximumVelocityApex;
                speed = maxSpeedCapacityMps;
                torsoAngle = 88.0f;
                cadence = 4.85f;
                strideLen = 2.44f;
                contactTime = 0.080f;
                verticalForce = 4.3f;
                note = $"MAX VELOCITY APEX (50-70m): Flying at {speed * 3.6f:F1} km/h with 0.080s ground contact time!";
            }
            else if (d < 90.0f)
            {
                phase = SprintPhase100m.Phase5_SpeedMaintenanceDecelResist;
                speed = maxSpeedCapacityMps * 0.985f;
                torsoAngle = 87.0f;
                cadence = 4.75f;
                strideLen = 2.40f;
                contactTime = 0.083f;
                verticalForce = 4.1f;
                note = "SPEED MAINTENANCE (70-90m): Resisting deceleration, maintaining pelvic height.";
            }
            else
            {
                phase = SprintPhase100m.Phase6_TorsoDipFinishLine;
                // The dip develops over 90–94 m and holds through the line — a real
                // athlete folds the clavicles forward progressively, not as a step
                // change at the 90 m mark (first-derivative continuity with Phase 5).
                float t = Mathf.Clamp01((d - 90.0f) / 4.0f);
                speed = maxSpeedCapacityMps * Mathf.Lerp(0.985f, 0.97f, t);
                torsoAngle = Mathf.Lerp(87.0f, 68.0f, t); // Aggressive forward torso lean dip
                cadence = Mathf.Lerp(4.75f, 4.70f, t);
                strideLen = Mathf.Lerp(2.40f, 2.36f, t);
                contactTime = Mathf.Lerp(0.083f, 0.088f, t);
                verticalForce = Mathf.Lerp(4.1f, 3.9f, t);
                armSweep = Mathf.Lerp(0f, -75.0f, t); // Backward arm sweep
                note = "TORSO DIP (90-100m): Clavicle forward plunge across the finish line!";
            }

            return new Sprint100mTelemetrySnapshot
            {
                currentPhase = phase,
                distanceCoveredMeters = d,
                instantaneousSpeedMps = speed,
                torsoAngleDegFromGround = torsoAngle,
                forwardLeanAngleDeg = 90.0f - torsoAngle,
                stepCadenceHertz = cadence,
                strideLengthMeters = strideLen,
                contactTimeSec = contactTime,
                verticalForceKn = verticalForce,
                armSweepAngleDeg = armSweep,
                phaseCoachingNote = note
            };
        }
    }
}
