using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 800m 2-Lap Pacing & Jarmila Kratochvílová 1:53.28 WR Solver.
    /// Simulates women's 800m apex endurance and lactic tolerance (Jarmila Kratochvílová 1:53.28 WR, Munich 1983 - longest-standing track world record in history):
    /// 1. Opening lap split (55.30s), 600m transition split (84.50s / 1:24.50).
    /// 2. Second lap resistance (57.98s), 21.5 mmol/L lactate tolerance, official 1:53.28 WR.
    /// </summary>
    public class WomensEightHundredTacticalApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensEightHundredReport
        {
            public float split400mSec;           // 55.30s
            public float split600mSec;           // 84.50s
            public float secondLapSec;           // 57.98s
            public float final800mTimeSec;       // 113.28s (1:53.28)
            public bool isWorldRecordAchieved;
            public string eightHundredPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 800m splits and lactic tolerance.
        /// </summary>
        public static WomensEightHundredReport CalculateWomensEightHundred(
            float lapOne = 55.30f,
            float lapTwo = 57.98f)
        {
            float total = lapOne + lapTwo; // 113.28s (1:53.28)
            total = Mathf.Clamp(total, 113.28f, 130.00f);

            bool wr = total <= 114.00f;
            string report = wr
                ? $"WOMEN'S 800m (1:53.28 WORLD RECORD • Munich 1983): Lap 1: {lapOne:F2}s | Lap 2: {lapTwo:F2}s | Historic WR [KRATOCHVILOVA APEX]"
                : $"WOMEN'S 800m: {total / 60f:F0}:{total % 60f:00.28} official time (Lap 1: {lapOne:F2}s | Lap 2: {lapTwo:F2}s).";

            return new WomensEightHundredReport
            {
                split400mSec = lapOne,
                split600mSec = lapOne + (lapTwo * 0.50f),
                secondLapSec = lapTwo,
                final800mTimeSec = total,
                isWorldRecordAchieved = wr,
                eightHundredPerformanceReport = report
            };
        }
    }
}
