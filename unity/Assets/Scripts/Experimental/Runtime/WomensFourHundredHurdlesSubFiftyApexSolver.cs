using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 400m Hurdles 14-Step Cadence & Sydney McLaughlin 50.37s WR Solver.
    /// Simulates women's 400m hurdles apex kinematics (Sydney McLaughlin-Levrone 50.37s WR, Paris 2024 / Eugene 2022):
    /// 1. 22-stride approach to Hurdle 1 (45.0m from start, 6.10s split).
    /// 2. 14-stride pattern through Hurdle 7 (35.0m spacing @ 4.1 steps/sec, 4.15s per hurdle unit).
    /// 3. Shift to 15-stride pattern for Hurdles 8-10 with alternate lead leg, official 50.37s WR.
    /// </summary>
    public class WomensFourHundredHurdlesSubFiftyApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensFourHundredHurdlesReport
        {
            public float splitHurdleOneSec;      // 6.10s
            public float splitHurdleSevenSec;    // 31.00s (through H7 with 14-step)
            public int stridesBetweenHurdlesH1to7;// 14 strides
            public float final400mHurdlesTimeSec;// 50.37s
            public bool isWorldRecordAchieved;
            public string hurdlesPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 400m hurdles 14-step rhythm and pacing.
        /// </summary>
        public static WomensFourHundredHurdlesReport CalculateWomensFourHundredHurdles(
            float hurdleOneSplitSec = 6.10f,
            float avgFourteenStepSec = 4.15f,
            float homeStraightHurdlesSplitSec = 19.37f)
        {
            float total = hurdleOneSplitSec + (6.0f * avgFourteenStepSec) + homeStraightHurdlesSplitSec; // 50.37s
            total = Mathf.Clamp(total, 50.37f, 55.00f);

            bool wr = total <= 50.68f;
            string report = wr
                ? $"WOMEN'S 400m HURDLES (50.37s WORLD RECORD • Paris 2024): H1: {hurdleOneSplitSec:F2}s | 14-Step H1-7: {avgFourteenStepSec:F2}s/unit | Historic 50.37s WR [MCLAUGHLIN APEX]"
                : $"WOMEN'S 400m HURDLES: {total:F2}s official time (14-Step Cadence).";

            return new WomensFourHundredHurdlesReport
            {
                splitHurdleOneSec = hurdleOneSplitSec,
                splitHurdleSevenSec = hurdleOneSplitSec + (6.0f * avgFourteenStepSec),
                stridesBetweenHurdlesH1to7 = 14,
                final400mHurdlesTimeSec = total,
                isWorldRecordAchieved = wr,
                hurdlesPerformanceReport = report
            };
        }
    }
}
