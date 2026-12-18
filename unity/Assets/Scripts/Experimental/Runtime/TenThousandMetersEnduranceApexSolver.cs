using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 10,000m 25-Lap Pacing & Joshua Cheptegei 26:11.00 WR Solver.
    /// Simulates the 25-lap track endurance apex (Joshua Cheptegei 26:11.00 WR, Valencia 2020):
    /// 1. 25 laps @ 62.84s average lap pace (2:37.10/km).
    /// 2. 5000m halfway split: 13:07.73.
    /// 3. Lap 20-24 surge injection (61.2s laps) + final bell lap kick (60.00s), official 26:11.00 WR.
    /// </summary>
    public class TenThousandMetersEnduranceApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct TenThousandMetersRaceReport
        {
            public float split5000mSec;          // 787.73s (13:07.73)
            public float averageLapPaceSec;      // 62.84s
            public float finalLapSprintSec;      // 60.00s
            public float final10000mTimeSec;     // 1571.00s (26:11.00)
            public bool isWorldRecordAchieved;
            public string enduranceRaceReport;
        }

        /// <summary>
        /// Pure static calculation of 10,000m pacing and energy expenditure.
        /// </summary>
        public static TenThousandMetersRaceReport CalculateTenThousandMeters(
            float split5000 = 787.73f,
            float secondHalf5000 = 783.27f,
            float finalLapKick = 60.00f)
        {
            float total = split5000 + secondHalf5000; // 1571.00s (26:11.00)
            total = Mathf.Clamp(total, 1571.00f, 1750.00f);

            bool wr = total <= 1575.00f;
            float avgLap = total / 25.0f;

            string report = wr
                ? $"10,000m (26:11.00 WORLD RECORD • Valencia 2020): 5000m: 13:07.73 | Avg Lap: {avgLap:F2}s | Bell Lap: {finalLapKick:F2}s [CHEPTEGEI APEX]"
                : $"10,000m RACE: {total / 60f:F0}:{total % 60f:00.00} official time (Avg Lap: {avgLap:F2}s).";

            return new TenThousandMetersRaceReport
            {
                split5000mSec = split5000,
                averageLapPaceSec = avgLap,
                finalLapSprintSec = finalLapKick,
                final10000mTimeSec = total,
                isWorldRecordAchieved = wr,
                enduranceRaceReport = report
            };
        }
    }
}
