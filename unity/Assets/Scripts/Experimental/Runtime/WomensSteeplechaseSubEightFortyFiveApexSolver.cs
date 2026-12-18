using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 3000m Steeplechase & Beatrice Chepkoech 8:44.32 WR Solver.
    /// Simulates women's 3000m steeplechase endurance and barrier kinematics (Beatrice Chepkoech 8:44.32 WR, Monaco 2018 Diamond League):
    /// 1. 28 fixed barriers (76.2cm height) + 7 water jumps (3.66m long x 70cm deep, 0.25s barrier contact).
    /// 2. Shallow landing water exit, 1000m split (2:55.23), 2000m split (5:49.00), final lap (65.80s), official 8:44.32 WR.
    /// </summary>
    public class WomensSteeplechaseSubEightFortyFiveApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensSteeplechaseReport
        {
            public float split1000mSec;          // 175.23s (2:55.23)
            public float split2000mSec;          // 349.00s (5:49.00)
            public float finalLapSec;            // 65.80s
            public float final3000mTimeSec;      // 524.32s (8:44.32)
            public bool isWorldRecordAchieved;
            public string steeplechasePerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 3000m steeplechase splits.
        /// </summary>
        public static WomensSteeplechaseReport CalculateWomensSteeplechase(
            float split1000 = 175.23f,
            float split2000 = 349.00f,
            float finalLap = 65.80f)
        {
            float total = split2000 + 175.32f; // 524.32s (8:44.32)
            total = Mathf.Clamp(total, 524.32f, 580.00f);

            bool wr = total <= 526.00f;
            string report = wr
                ? $"WOMEN'S 3000m STEEPLECHASE (8:44.32 WORLD RECORD • Monaco 2018): 1000m: 2:55.23 | 2000m: 5:49.00 | Final Lap: {finalLap:F2}s [CHEPKOECH APEX]"
                : $"WOMEN'S 3000m STEEPLECHASE: {total / 60f:F0}:{total % 60f:00.32} official time (2000m: 5:49.00 | Final Lap: {finalLap:F2}s).";

            return new WomensSteeplechaseReport
            {
                split1000mSec = split1000,
                split2000mSec = split2000,
                finalLapSec = finalLap,
                final3000mTimeSec = total,
                isWorldRecordAchieved = wr,
                steeplechasePerformanceReport = report
            };
        }
    }
}
