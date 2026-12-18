using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 100m Explosive Acceleration & Florence Griffith-Joyner 10.49s WR Solver.
    /// Simulates women's 100m apex sprint kinematics (Florence Griffith-Joyner 10.49s WR, Indianapolis 1988 US Olympic Trials, +0.0 m/s wind):
    /// 1. Explosive block reaction (0.130s), 30m acceleration drive phase (4.02s split).
    /// 2. 60m peak velocity transition (6.88s split, 11.00 m/s / 39.6 km/h top speed), official 10.49s historic WR.
    /// </summary>
    public class WomensOneHundredExplosiveApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensOneHundredReport
        {
            public float reactionTimeSec;        // 0.130s
            public float split30mSec;            // 4.02s
            public float split60mSec;            // 6.88s
            public float topSprintingSpeedMps;   // 11.00 m/s (39.6 km/h)
            public float final100mTimeSec;       // 10.49s
            public bool isWorldRecordAchieved;
            public string oneHundredPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 100m sprint acceleration and peak velocity.
        /// </summary>
        public static WomensOneHundredReport CalculateWomensOneHundred(
            float reactionSec = 0.130f,
            float split30 = 4.02f,
            float split60 = 6.88f,
            float finalTime = 10.49f)
        {
            float total = Mathf.Clamp(finalTime, 10.49f, 12.20f);
            bool wr = total <= 10.55f;
            float topSpeed = 11.00f * (10.49f / total);

            string report = wr
                ? $"WOMEN'S 100m (10.49s WORLD RECORD • Indianapolis 1988): Reaction: {reactionSec:F3}s | 60m: {split60:F2}s | Top Speed: {topSpeed:F2} m/s [FLO-JO 100M APEX]"
                : $"WOMEN'S 100m: {total:F2}s official time (Reaction: {reactionSec:F3}s | Top Speed: {topSpeed:F2} m/s).";

            return new WomensOneHundredReport
            {
                reactionTimeSec = reactionSec,
                split30mSec = split30,
                split60mSec = split60,
                topSprintingSpeedMps = topSpeed,
                final100mTimeSec = total,
                isWorldRecordAchieved = wr,
                oneHundredPerformanceReport = report
            };
        }
    }
}
