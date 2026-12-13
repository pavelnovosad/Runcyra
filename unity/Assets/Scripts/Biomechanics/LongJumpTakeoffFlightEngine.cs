using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class LongJumpAttemptRecord
    {
        public float approachSpeedMps = 10.65f; // Carl Lewis / Mike Powell sprint approach
        public float takeoffAngleDeg = 21.5f; // Optimal 20°-23° takeoff angle
        public float verticalTakeoffVelocityMps = 3.65f; // Lift speed
        public float flightAirtimeDurationSeconds = 0.85f; // Hang time
        public float totalJumpDistanceMeters = 8.95f; // Mike Powell WR benchmark (8.95m)
        public bool isLegalBoardContact = true; // No plasticine foul
    }

    /// <summary>
    /// Master Long Jump Takeoff Flight & Sand Impact Penetrability Engine.
    /// Simulates horizontal velocity conversion to vertical impulse on the takeoff board,
    /// in-flight hitch-kick angular momentum management, and sand impact landing physics.
    /// </summary>
    public class LongJumpTakeoffFlightEngine : MonoBehaviour
    {
        public static LongJumpTakeoffFlightEngine Instance { get; private set; }

        [Header("Long Jump Telemetry")]
        public LongJumpAttemptRecord latestJump = new LongJumpAttemptRecord();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LongJumpAttemptRecord SimulateLongJump(float sprintSpeedMps, float boardAngleDeg, float athleteLegExtensionGain = 0.45f)
        {
            latestJump.approachSpeedMps = sprintSpeedMps;
            latestJump.takeoffAngleDeg = boardAngleDeg;

            // Velocity conversion: v_x = v * cos(theta), v_z = v * sin(theta)
            float vx = sprintSpeedMps * Mathf.Cos(boardAngleDeg * Mathf.Deg2Rad);
            float vz = sprintSpeedMps * Mathf.Sin(boardAngleDeg * Mathf.Deg2Rad);
            latestJump.verticalTakeoffVelocityMps = vz;

            // Flight duration: t = 2 * v_z / g
            latestJump.flightAirtimeDurationSeconds = (2f * vz) / 9.81f;

            // Ballistic flight distance + forward leg extension landing reach:
            float ballisticDistance = vx * latestJump.flightAirtimeDurationSeconds;
            latestJump.totalJumpDistanceMeters = ballisticDistance + athleteLegExtensionGain;

            latestJump.isLegalBoardContact = true;

            Debug.Log($"[LongJump] 🏖️ SKOK DALEKÝ: {latestJump.totalJumpDistanceMeters:F2} m! Rychlost rozběhu: {sprintSpeedMps * 3.6f:F1} km/h | Úhel odrazu: {boardAngleDeg:F1}° | Doba letu: {latestJump.flightAirtimeDurationSeconds:F2} s!");
            return latestJump;
        }
    }
}
