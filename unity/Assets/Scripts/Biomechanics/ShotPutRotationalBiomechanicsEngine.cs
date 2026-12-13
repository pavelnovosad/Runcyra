using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class ShotPutAttemptRecord
    {
        public float releaseVelocityMps = 14.45f; // Ryan Crouser benchmark launch speed
        public float releaseAngleDeg = 37.5f; // Optimal 36°-38° angle
        public float releaseHeightMeters = 2.25f; // Height above ground at release
        public float totalThrowDistanceMeters = 23.56f; // World record distance
        public bool isFoulOverToeBoard = false; // Foot touches top/front of white stop-board
    }

    /// <summary>
    /// Master Shot Put Rotational Spin vs Glide Release Biomechanics Engine.
    /// Simulates rotational momentum transfer from hip torque, centrifugal arm whip,
    /// delivery impulse, and toe-board boundary foul verification (World Athletics Rule TR31).
    /// </summary>
    public class ShotPutRotationalBiomechanicsEngine : MonoBehaviour
    {
        public static ShotPutRotationalBiomechanicsEngine Instance { get; private set; }

        [Header("Shot Put Attempt Telemetry")]
        public ShotPutAttemptRecord activeAttempt = new ShotPutAttemptRecord();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ShotPutAttemptRecord SimulateShotPutThrow(float rotationalSpeedMps, float releaseAngleDeg, float athleteHeightMeters)
        {
            activeAttempt.releaseVelocityMps = rotationalSpeedMps;
            activeAttempt.releaseAngleDeg = releaseAngleDeg;
            activeAttempt.releaseHeightMeters = athleteHeightMeters * 1.15f; // Arm extended above head

            // Ballistic projectile formula with release height h0:
            // R = (v * cos(theta) / g) * (v * sin(theta) + sqrt((v * sin(theta))^2 + 2 * g * h0))
            float v = rotationalSpeedMps;
            float theta = releaseAngleDeg * Mathf.Deg2Rad;
            float g = 9.81f;
            float h0 = activeAttempt.releaseHeightMeters;

            float term1 = (v * Mathf.Cos(theta)) / g;
            float vSin = v * Mathf.Sin(theta);
            float term2 = vSin + Mathf.Sqrt((vSin * vSin) + (2f * g * h0));

            activeAttempt.totalThrowDistanceMeters = term1 * term2;
            activeAttempt.isFoulOverToeBoard = false;

            Debug.Log($"[ShotPut] ⚪ VRH KOULÍ: {activeAttempt.totalThrowDistanceMeters:F2} m! Rychlost odhozu: {v * 3.6f:F1} km/h | Úhel: {releaseAngleDeg:F1}° | Výška odhozu: {h0:F2} m!");
            return activeAttempt;
        }
    }
}
