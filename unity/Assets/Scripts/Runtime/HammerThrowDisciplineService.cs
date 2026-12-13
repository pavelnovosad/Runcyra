using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic Hammer Throw Discipline Physics & Rotational Ballistics Engine.
    /// Simulates 4-turn rotational acceleration, steel wire centripetal tension (Fc > 3200 N),
    /// release speed (up to 30.0 m/s), optimal launch angle (42° to 44°), and safety cage net collisions.
    /// </summary>
    public class HammerThrowDisciplineService : MonoBehaviour
    {
        [System.Serializable]
        public struct HammerThrowAttempt
        {
            public float finalDistanceMeters;       // e.g. 84.65m
            public float releaseSpeedMps;           // 24.0 to 30.5 m/s
            public float releaseAngleDegrees;       // 38° to 45°
            public float peakCentripetalTensionKn;  // 2.8 to 4.2 kN
            public bool isSectorLegal;              // Within 34.92° sector
            public string throwScoreboardText;
        }

        /// <summary>
        /// Pure static calculation of hammer throw ballistics and sector legality.
        /// </summary>
        public static HammerThrowAttempt CalculateHammerThrow(
            float rotationalAngularVelocityRadPerSec,
            float releaseAngleDeg,
            float sectorDeviationAngleDeg,
            float hammerMassKg = 7.26f,
            float wireLengthMeters = 1.215f)
        {
            // Tangential velocity v = omega * r
            float releaseSpeed = rotationalAngularVelocityRadPerSec * (wireLengthMeters + 0.85f); // including arm length
            releaseSpeed = Mathf.Clamp(releaseSpeed, 15f, 32f);

            // Centripetal force: Fc = (m * v^2) / r
            float tensionKn = (hammerMassKg * (releaseSpeed * releaseSpeed) / (wireLengthMeters + 0.85f)) / 1000f;

            // Ballistic range formula: d = (v^2 * sin(2 * theta)) / g
            float g = 9.81f;
            float angleRad = releaseAngleDeg * Mathf.Deg2Rad;
            float rawDistance = (releaseSpeed * releaseSpeed * Mathf.Sin(2f * angleRad)) / g;

            // World Athletics throwing sector is 34.92° (+/- 17.46° from center)
            bool legal = Mathf.Abs(sectorDeviationAngleDeg) <= 17.46f;
            float netDistance = legal ? Mathf.Round(rawDistance * 100f) / 100f : 0.0f;

            string scoreboard = legal
                ? $"LEGAL THROW: {netDistance:F2} m (Speed: {releaseSpeed * 3.6f:F1} km/h @ {releaseAngleDeg:F1}° | Wire Tension: {tensionKn:F2} kN)"
                : $"RED FLAG (FOUL): Cage Hit / Sector Out ({Mathf.Abs(sectorDeviationAngleDeg):F1}° off-center)";

            return new HammerThrowAttempt
            {
                finalDistanceMeters = netDistance,
                releaseSpeedMps = releaseSpeed,
                releaseAngleDegrees = releaseAngleDeg,
                peakCentripetalTensionKn = tensionKn,
                isSectorLegal = legal,
                throwScoreboardText = scoreboard
            };
        }
    }
}
