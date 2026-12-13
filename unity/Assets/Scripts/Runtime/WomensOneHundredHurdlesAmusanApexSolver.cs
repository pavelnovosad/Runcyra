using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 100m Hurdles 3-Step Cadence & Tobi Amusan 12.12s WR Solver.
    /// Simulates women's sprint hurdles apex kinematics (Tobi Amusan 12.12s WR, Eugene 2022 World Championships, +0.9 m/s wind):
    /// 1. 8-stride drive to Hurdle 1 (13.0m from start, 2.38s split).
    /// 2. 3-stride cadence pattern across 10 hurdles (8.50m spacing @ 4.7 steps/sec, 0.93s per hurdle unit).
    /// 3. Rapid trail leg pull-through across 0.838m crossbar height, official 12.12s WR.
    /// </summary>
    public class WomensOneHundredHurdlesAmusanApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensOneHundredHurdlesReport
        {
            public float splitHurdleOneSec;      // 2.38s
            public float averageThreeStepUnitSec;// 0.93s
            public float final100mHurdlesTimeSec;// 12.12s
            public float hurdleCrossbarHeightMeters;// 0.838 m
            public bool isWorldRecordAchieved;
            public string hurdlesPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 100m hurdles 3-step rhythm and pacing.
        /// </summary>
        public static WomensOneHundredHurdlesReport CalculateWomensOneHundredHurdles(
            float hurdleOneSplitSec = 2.38f,
            float avgThreeStepSec = 0.93f,
            float runInSplitSec = 1.37f)
        {
            float total = hurdleOneSplitSec + (9.0f * avgThreeStepSec) + runInSplitSec; // 12.12s
            total = Mathf.Clamp(total, 12.12f, 13.80f);

            bool wr = total <= 12.18f;
            string report = wr
                ? $"WOMEN'S 100m HURDLES (12.12s WORLD RECORD • Eugene 2022): H1: {hurdleOneSplitSec:F2}s | 3-Step Cadence: {avgThreeStepSec:F2}s/unit | 8.50m Spacing [AMUSAN APEX]"
                : $"WOMEN'S 100m HURDLES: {total:F2}s official time (Avg Unit: {avgThreeStepSec:F2}s).";

            return new WomensOneHundredHurdlesReport
            {
                splitHurdleOneSec = hurdleOneSplitSec,
                averageThreeStepUnitSec = avgThreeStepSec,
                final100mHurdlesTimeSec = total,
                hurdleCrossbarHeightMeters = 0.838f,
                isWorldRecordAchieved = wr,
                hurdlesPerformanceReport = report
            };
        }
    }
}
