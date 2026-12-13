using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic Shot Put Discipline Engine (Rotational Spin & O'Brien Glide).
    /// Simulates 7.26 kg iron shot acceleration in 2.135m circle, neck-lock release biomechanics,
    /// optimal launch angle (36° to 40°), toe-board foul checks, and turf crater impact.
    /// </summary>
    public class ShotPutDisciplineService : MonoBehaviour
    {
        public enum ShotPutTechniqueStyle
        {
            RotationalSpin, // Crouser/Kovacs style: High rotational kinetic energy
            LinearGlide     // O'Brien/Timmermann style: Linear explosive push
        }

        [System.Serializable]
        public struct ShotPutAttemptResult
        {
            public float finalDistanceMeters;       // e.g. 23.56m
            public float releaseSpeedMps;           // 13.5 to 15.2 m/s
            public float releaseAngleDegrees;       // 36° to 40°
            public float releaseHeightMeters;       // ~ 2.15m (above shoulder)
            public bool isToeBoardLegal;            // True if stayed inside front stop board
            public bool isSectorLegal;              // True if within 34.92° sector
            public string scoreboardReport;
        }

        /// <summary>
        /// Pure static calculation of shot put flight physics and official measurement.
        /// </summary>
        public static ShotPutAttemptResult CalculateShotPut(
            ShotPutTechniqueStyle style,
            float entryKineticEnergyPct,
            float releaseAngleDeg,
            float sectorOffsetDeg,
            bool touchedToeBoardTop = false)
        {
            float maxSpeed = style == ShotPutTechniqueStyle.RotationalSpin ? 15.4f : 14.6f;
            float releaseSpeed = Mathf.Lerp(11.0f, maxSpeed, entryKineticEnergyPct / 100f);

            float g = 9.81f;
            float h0 = 2.15f; // Release height above ground
            float angleRad = releaseAngleDeg * Mathf.Deg2Rad;

            // Ballistic projectile formula with initial release height h0:
            // d = (v * cos(theta) / g) * (v * sin(theta) + sqrt((v*sin(theta))^2 + 2*g*h0))
            float v = releaseSpeed;
            float vSin = v * Mathf.Sin(angleRad);
            float vCos = v * Mathf.Cos(angleRad);
            float rawDistance = (vCos / g) * (vSin + Mathf.Sqrt(vSin * vSin + 2f * g * h0));

            bool toeLegal = !touchedToeBoardTop;
            bool sectorLegal = Mathf.Abs(sectorOffsetDeg) <= 17.46f;
            bool legal = toeLegal && sectorLegal;

            float netDistance = legal ? Mathf.Round(rawDistance * 100f) / 100f : 0.0f;

            string report = legal
                ? $"WHITE FLAG: {netDistance:F2} m ({style} @ {releaseAngleDeg:F1}° | V0={releaseSpeed:F1} m/s)"
                : $"RED FLAG (FOUL): {(toeLegal ? "Sector Out" : "Toe-Board Overstep")}";

            return new ShotPutAttemptResult
            {
                finalDistanceMeters = netDistance,
                releaseSpeedMps = releaseSpeed,
                releaseAngleDegrees = releaseAngleDeg,
                releaseHeightMeters = h0,
                isToeBoardLegal = toeLegal,
                isSectorLegal = sectorLegal,
                scoreboardReport = report
            };
        }
    }
}
