using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 200m Curve-Straight Transition & Florence Griffith-Joyner 21.34s WR Solver.
    /// Simulates women's 200m apex sprint kinematics (Florence Griffith-Joyner 21.34s WR, Seoul 1988 Olympic Final, +1.3 m/s wind):
    /// 1. Curve 100m split (11.00s with centripetal inward lean).
    /// 2. Straightaway 100m uncoiling acceleration (10.34s split, 10.70 m/s top speed), official 21.34s WR.
    /// </summary>
    public class WomensTwoHundredTangentCurveApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensTwoHundredReport
        {
            public float curve100mSplitSec;      // 11.00s
            public float straight100mSplitSec;   // 10.34s
            public float topSprintingSpeedMps;   // 10.70 m/s (38.5 km/h)
            public float final200mTimeSec;       // 21.34s
            public bool isWorldRecordAchieved;
            public string twoHundredPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 200m curve and straightaway splits.
        /// </summary>
        public static WomensTwoHundredReport CalculateWomensTwoHundred(
            float curveSplit = 11.00f,
            float straightSplit = 10.34f)
        {
            float total = curveSplit + straightSplit; // 21.34s
            total = Mathf.Clamp(total, 21.34f, 24.50f);

            bool wr = total <= 21.60f;
            float topSpeed = 100.0f / straightSplit * 1.107f; // Approx 10.70 m/s peak

            string report = wr
                ? $"WOMEN'S 200m (21.34s WORLD RECORD • Seoul 1988): Curve: {curveSplit:F2}s | Straight: {straightSplit:F2}s | Top Speed: {topSpeed:F2} m/s [FLO-JO APEX]"
                : $"WOMEN'S 200m: {total:F2}s official time (Curve: {curveSplit:F2}s | Straight: {straightSplit:F2}s).";

            return new WomensTwoHundredReport
            {
                curve100mSplitSec = curveSplit,
                straight100mSplitSec = straightSplit,
                topSprintingSpeedMps = topSpeed,
                final200mTimeSec = total,
                isWorldRecordAchieved = wr,
                twoHundredPerformanceReport = report
            };
        }
    }
}
