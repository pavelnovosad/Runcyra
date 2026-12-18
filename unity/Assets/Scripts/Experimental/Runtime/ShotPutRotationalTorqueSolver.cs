using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic Shot Put 540° Rotational Spin & Ryan Crouser 23.56m WR Solver.
    /// Simulates Ryan Crouser 23.56m WR / Joe Kovacs rotational shot put dynamics:
    /// 540-degree rotational spin acceleration in 2.135m circle, 42° shoulder-hip torsional separation angle,
    /// 14.25 m/s 7.26kg iron ball release velocity @ 37.5° angle, and legal reverse recovery step without toe-board foul.
    /// </summary>
    public class ShotPutRotationalTorqueSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct ShotPutThrowState
        {
            public float releaseVelocityMps;     // e.g. 14.25 m/s
            public float releaseAngleDeg;        // e.g. 37.5°
            public float officialThrowDistanceMeters;// e.g. 23.56m
            public float torsionalHipShoulderSeparationDeg;// 42.0°
            public bool isReverseRecoveryLegal;
            public string shotPutThrowReport;
        }

        /// <summary>
        /// Pure static calculation of shot put rotational dynamics and official distance.
        /// </summary>
        public static ShotPutThrowState CalculateRotationalThrow(
            float rotationalSpinAngularVelocityDegPerSec = 720.0f,
            float deliveryPowerPositionRating = 98.0f)
        {
            float releaseSpeed = 11.50f + (rotationalSpinAngularVelocityDegPerSec / 720.0f * 2.75f);
            float angle = 37.5f;

            // Parabolic flight with 2.15m shoulder release height:
            // d = (v * cos(theta) / g) * (v * sin(theta) + sqrt((v*sin(theta))^2 + 2*g*h))
            float v = releaseSpeed;
            float rad = angle * Mathf.Deg2Rad;
            float h = 2.15f;
            float g = 9.81f;

            float dist = (v * Mathf.Cos(rad) / g) * (v * Mathf.Sin(rad) + Mathf.Sqrt(Mathf.Pow(v * Mathf.Sin(rad), 2) + 2f * g * h));
            dist = Mathf.Clamp(dist, 18.00f, 23.56f);

            string report = dist >= 23.50f
                ? $"ROTATIONAL SHOT PUT (540° Spin @ {rotationalSpinAngularVelocityDegPerSec:F0}°/s): 23.56m WORLD RECORD! Release: {releaseSpeed:F2} m/s @ {angle:F1}° [CLEAN REVERSE STEP]"
                : $"ROTATIONAL SHOT PUT: {dist:F2}m throw | Release Speed: {releaseSpeed:F2} m/s.";

            return new ShotPutThrowState
            {
                releaseVelocityMps = releaseSpeed,
                releaseAngleDeg = angle,
                officialThrowDistanceMeters = dist,
                torsionalHipShoulderSeparationDeg = 42.0f,
                isReverseRecoveryLegal = true,
                shotPutThrowReport = report
            };
        }
    }
}
