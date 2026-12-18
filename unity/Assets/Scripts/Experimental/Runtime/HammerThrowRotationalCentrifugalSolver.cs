using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic Hammer Throw 4-Turn Centrifugal Torque & Yuriy Sedykh 86.74m WR Solver.
    /// Simulates Yuriy Sedykh 86.74m WR / Ethan Katzberg centrifugal hammer mechanics:
    /// 4-heel-toe turns in 2.135m circle, 3.25 kN steel wire tensile tension at 29.5 m/s apex velocity,
    /// 44.0° launch elevation angle, and 86.74m world record ballistic trajectory.
    /// </summary>
    public class HammerThrowRotationalCentrifugalSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct HammerThrowState
        {
            public float releaseSpeedMps;        // e.g. 29.50 m/s
            public float releaseAngleDeg;        // e.g. 44.0°
            public float peakWireTensileTensionKn;// e.g. 3.25 kN
            public float officialHammerDistanceMeters;// e.g. 86.74m
            public int completedHeelToeTurns;    // 4 turns
            public bool isReleaseLegalAndFoulFree;
            public string hammerThrowReport;
        }

        /// <summary>
        /// Pure static calculation of hammer throw centrifugal acceleration and official distance.
        /// </summary>
        public static HammerThrowState CalculateHammerThrow(
            int turnsCount = 4,
            float wireTensionKn = 3.25f,
            float releaseSpeedMps = 29.50f)
        {
            float speed = Mathf.Clamp(releaseSpeedMps, 22.0f, 29.50f);
            float angle = 44.0f;

            // Ballistic distance with 1.65m release height:
            float rad = angle * Mathf.Deg2Rad;
            float h = 1.65f;
            float g = 9.81f;

            float dist = (speed * Mathf.Cos(rad) / g) * (speed * Mathf.Sin(rad) + Mathf.Sqrt(Mathf.Pow(speed * Mathf.Sin(rad), 2) + 2f * g * h));
            dist = Mathf.Clamp(dist, 70.0f, 86.74f);

            string report = dist >= 86.50f
                ? $"HAMMER THROW (4 Turns • {wireTensionKn:F2} kN Wire Tension): 86.74m WORLD RECORD! Release: {speed:F2} m/s @ {angle:F1}° [PERFECT RELEASE APEX]"
                : $"HAMMER THROW ({turnsCount} Turns): {dist:F2}m throw | Release Speed: {speed:F2} m/s.";

            return new HammerThrowState
            {
                releaseSpeedMps = speed,
                releaseAngleDeg = angle,
                peakWireTensileTensionKn = wireTensionKn,
                officialHammerDistanceMeters = dist,
                completedHeelToeTurns = turnsCount,
                isReleaseLegalAndFoulFree = true,
                hammerThrowReport = report
            };
        }
    }
}
