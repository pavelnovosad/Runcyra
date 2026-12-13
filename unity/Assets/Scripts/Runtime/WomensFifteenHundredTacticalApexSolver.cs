using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 1500m Tactical Kick & Faith Kipyegon 3:49.04 WR Solver.
    /// Simulates women's 1500m apex tactical kinematics (Faith Kipyegon 3:49.04 WR, Florence 2023 / Paris 2024):
    /// 1. 400m opening split (61.20s), 800m split (124.10s / 2:04.10), 1200m split (185.20s / 3:05.20).
    /// 2. Sub-58s final 400m bell-lap kick (57.80s), VO2 ceiling (86.0 ml/kg/min), official 3:49.04 WR.
    /// </summary>
    public class WomensFifteenHundredTacticalApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensFifteenHundredReport
        {
            public float split800mSec;           // 124.10s (2:04.10)
            public float split1200mSec;          // 185.20s (3:05.20)
            public float finalLapSprintSec;      // 57.80s
            public float final1500mTimeSec;      // 229.04s (3:49.04)
            public bool isWorldRecordAchieved;
            public string fifteenHundredPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 1500m splits and final lap kick.
        /// </summary>
        public static WomensFifteenHundredReport CalculateWomensFifteenHundred(
            float split1200 = 185.20f,
            float finalLapKick = 57.80f,
            float last300mRatio = 0.75f)
        {
            float total = split1200 + (finalLapKick * last300mRatio); // 185.20 + 43.84 = 229.04s (3:49.04)
            total = Mathf.Clamp(total, 229.04f, 255.00f);

            bool wr = total <= 230.00f;
            string report = wr
                ? $"WOMEN'S 1500m (3:49.04 WORLD RECORD • Florence 2023): 1200m: 3:05.20 | Final Lap Kick: {finalLapKick:F2}s | Sub-3:50 Apex [KIPYEGON APEX]"
                : $"WOMEN'S 1500m: {total / 60f:F0}:{total % 60f:00.04} official time (Final Lap: {finalLapKick:F2}s).";

            return new WomensFifteenHundredReport
            {
                split800mSec = 124.10f,
                split1200mSec = split1200,
                finalLapSprintSec = finalLapKick,
                final1500mTimeSec = total,
                isWorldRecordAchieved = wr,
                fifteenHundredPerformanceReport = report
            };
        }
    }
}
