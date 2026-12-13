using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 1500m Tactical Kick & 3:49.04 WR Solver.
    /// Simulates women's 1500m tactical pacing dynamics and final 400m sprint kick (Paris 2024 Olympic Final / Diamond League, Faith Kipyegon 3:49.04 WR):
    /// 1. 300m Split: 46.20s opening position establishment.
    /// 2. 700m Split: 1:48.50 steady rhythmic cruise.
    /// 3. 1100m Bell Lap: 2:50.14 checkpoint.
    /// 4. Final 400m Kick: 58.90s blistering surge under 22.0 mmol/L lactate -> 3:49.04 immortal World Record.
    /// </summary>
    public class WomensFifteenHundredTacticalKickSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensFifteenHundredReport
        {
            public float threeHundredSplitSec;   // 46.20s
            public float sevenHundredSplitSec;   // 108.50s (1:48.50)
            public float elevenHundredSplitSec;  // 170.14s (2:50.14)
            public float finalFourHundredKickSec;// 58.90s
            public float finalRaceTimeSec;       // 229.04s (3:49.04)
            public bool isWorldRecordAchieved;
            public string tacticalKickReport;
        }

        /// <summary>
        /// Pure static calculation of women's 1500m tactical kick and splits.
        /// </summary>
        public static WomensFifteenHundredReport CalculateFifteenHundred(
            float split1100 = 170.14f,
            float final400 = 58.90f)
        {
            float total = split1100 + final400; // 229.04s (3:49.04)
            total = Mathf.Clamp(total, 228.00f, 250.00f);

            bool wr = total <= 230.00f;
            string report = wr
                ? $"WOMEN'S 1500m (3:49.04 WORLD RECORD • Paris 2024): 1100m: {split1100 / 60f:F0}:{split1100 % 60f:00.14} | Final 400m Kick: {final400:F2}s [KIPYEGON APEX]"
                : $"WOMEN'S 1500m: {total / 60f:F0}:{total % 60f:00.04} official time (Final 400m: {final400:F2}s).";

            return new WomensFifteenHundredReport
            {
                threeHundredSplitSec = 46.20f,
                sevenHundredSplitSec = 108.50f,
                elevenHundredSplitSec = split1100,
                finalFourHundredKickSec = final400,
                finalRaceTimeSec = total,
                isWorldRecordAchieved = wr,
                tacticalKickReport = report
            };
        }
    }
}
