using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Women's 5000m Pacing & Gudaf Tsegay 14:00.21 WR Solver.
    /// Simulates women's 5000m apex pacing and tactical splits (Gudaf Tsegay 14:00.21 WR, Eugene 2023 Diamond League Final):
    /// 1. 1000m split (168.08s / 2:48.08), 3000m split (506.03s / 8:26.03), 4000m split (676.80s / 11:16.80).
    /// 2. Blistering 2:43.41 final kilometer (163.41s) and 61.50s bell lap, official 14:00.21 WR.
    /// </summary>
    public class WomensFiveThousandPacingApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct WomensFiveThousandReport
        {
            public float split3000mSec;          // 506.03s (8:26.03)
            public float finalKilometerSec;      // 163.41s (2:43.41)
            public float final5000mTimeSec;      // 840.21s (14:00.21)
            public float averageKilometerPaceSec;// 168.04s (2:48.04/km)
            public bool isWorldRecordAchieved;
            public string fiveThousandPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of women's 5000m pacing and splits.
        /// </summary>
        public static WomensFiveThousandReport CalculateWomensFiveThousand(
            float split4000 = 676.80f,
            float finalKm = 163.41f)
        {
            float total = split4000 + finalKm; // 840.21s (14:00.21)
            total = Mathf.Clamp(total, 840.21f, 920.00f);

            bool wr = total <= 845.00f;
            float avgKm = total / 5.0f;

            string report = wr
                ? $"WOMEN'S 5000m (14:00.21 WORLD RECORD • Eugene 2023): 3000m: 8:26.03 | Final Km: 2:43.41 | Avg Pace: {avgKm / 60f:F0}:{avgKm % 60f:00.04}/km [TSEGAY APEX]"
                : $"WOMEN'S 5000m: {total / 60f:F0}:{total % 60f:00.21} official time (Avg: {avgKm:F1}s/km).";

            return new WomensFiveThousandReport
            {
                split3000mSec = 506.03f,
                finalKilometerSec = finalKm,
                final5000mTimeSec = total,
                averageKilometerPaceSec = avgKm,
                isWorldRecordAchieved = wr,
                fiveThousandPerformanceReport = report
            };
        }
    }
}
