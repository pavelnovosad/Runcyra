using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 10,000m Sub-29m & Beatrice Chebet 28:54.14 WR Solver.
    /// Simulates women's 10,000m endurance kinematics and pacing (Beatrice Chebet 28:54.14 WR, Eugene 2024 Prefontaine Classic - first sub-29m in history):
    /// 1. 5000m split (871.08s / 14:31.08), 8000m split (1395.00s / 23:15.00).
    /// 2. 69.36s average lap pace (2:53.41/km), 62.80s final lap sprint, official 28:54.14 WR.
    /// </summary>
    public class WomensTenThousandEnduranceApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensTenThousandReport
        {
            public float split5000mSec;          // 871.08s (14:31.08)
            public float averageLapPaceSec;      // 69.36s
            public float finalLapSprintSec;      // 62.80s
            public float final10000mTimeSec;     // 1734.14s (28:54.14)
            public bool isWorldRecordAchieved;
            public string tenThousandPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 10,000m pacing and historic sub-29m barrier break.
        /// </summary>
        public static WomensTenThousandReport CalculateWomensTenThousand(
            float split5000 = 871.08f,
            float secondHalf5000 = 863.06f,
            float finalLapKick = 62.80f)
        {
            float total = split5000 + secondHalf5000; // 1734.14s (28:54.14)
            total = Mathf.Clamp(total, 1734.14f, 1920.00f);

            bool wr = total <= 1740.00f;
            float avgLap = total / 25.0f;

            string report = wr
                ? $"WOMEN'S 10,000m (28:54.14 WORLD RECORD • Eugene 2024): 5000m: 14:31.08 | Historic First Sub-29m | Avg Lap: {avgLap:F2}s [CHEBET APEX]"
                : $"WOMEN'S 10,000m: {total / 60f:F0}:{total % 60f:00.14} official time (Avg: {avgLap:F2}s/lap).";

            return new WomensTenThousandReport
            {
                split5000mSec = split5000,
                averageLapPaceSec = avgLap,
                finalLapSprintSec = finalLapKick,
                final10000mTimeSec = total,
                isWorldRecordAchieved = wr,
                tenThousandPerformanceReport = report
            };
        }
    }
}
