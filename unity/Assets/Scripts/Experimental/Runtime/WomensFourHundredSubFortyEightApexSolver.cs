using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 400m Lactic Speed Pacing & Marita Koch 47.60s WR Solver.
    /// Simulates women's 400m apex glycolytic sprint power (Marita Koch 47.60s WR, Canberra 1985 World Cup):
    /// 1. Explosive 100m split (11.30s), 200m split (22.40s), 300m split (34.10s).
    /// 2. Final 100m deceleration resistance (13.50s split, 22.5 mmol/L lactate wall), official 47.60s historic WR.
    /// </summary>
    public class WomensFourHundredSubFortyEightApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensFourHundredReport
        {
            public float split100mSec;           // 11.30s
            public float split200mSec;           // 22.40s
            public float split300mSec;           // 34.10s
            public float final100mSec;           // 13.50s
            public float final400mTimeSec;       // 47.60s
            public bool isWorldRecordAchieved;
            public string fourHundredPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 400m speed pacing and glycolytic resistance.
        /// </summary>
        public static WomensFourHundredReport CalculateWomensFourHundred(
            float split300 = 34.10f,
            float last100 = 13.50f)
        {
            float total = split300 + last100; // 47.60s
            total = Mathf.Clamp(total, 47.60f, 52.00f);

            bool wr = total <= 47.99f;
            string report = wr
                ? $"WOMEN'S 400m (47.60s WORLD RECORD • Canberra 1985): 200m: 22.40s | 300m: {split300:F2}s | Sub-48s Apex [KOCH APEX]"
                : $"WOMEN'S 400m: {total:F2}s official time (300m: {split300:F2}s | Last 100m: {last100:F2}s).";

            return new WomensFourHundredReport
            {
                split100mSec = 11.30f,
                split200mSec = 22.40f,
                split300mSec = split300,
                final100mSec = last100,
                final400mTimeSec = total,
                isWorldRecordAchieved = wr,
                fourHundredPerformanceReport = report
            };
        }
    }
}
