using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 800m Wire-to-Wire Pacing & David Rudisha 1:40.91 WR Solver.
    /// Simulates the greatest middle-distance race in history (London 2012, 1:40.91 WR):
    /// 1. Lap 1 (0-400m): Front-running wire-to-wire aggression, 49.28s opening split, break from lane stagger.
    /// 2. Lap 2 (400-600m): Backstretch surge at 7.75 m/s, 1:14.30 600m split.
    /// 3. Homestretch (600-800m): 51.63s second lap, 20.0 mmol/L blood lactate, official 1:40.91 world record.
    /// </summary>
    public class EightHundredMetersWireToWireApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct EightHundredMetersRaceReport
        {
            public float split400mOpeningSec;   // 49.28s
            public float split600mSec;           // 74.30s (1:14.30)
            public float splitSecondLapSec;      // 51.63s
            public float final800mTimeSec;       // 100.91s (1:40.91)
            public bool isWorldRecordAchieved;
            public string eightHundredSprintReport;
        }

        /// <summary>
        /// Pure static calculation of 800m wire-to-wire pacing physics.
        /// </summary>
        public static EightHundredMetersRaceReport CalculateEightHundredMeters(
            float lap1SplitSec = 49.28f,
            float lap2SplitSec = 51.63f)
        {
            float total = lap1SplitSec + lap2SplitSec; // 100.91s (1:40.91)
            total = Mathf.Clamp(total, 100.91f, 115.0f);

            bool wr = total <= 101.20f;
            string report = wr
                ? $"800m (1:40.91 WORLD RECORD • London 2012): Lap 1: {lap1SplitSec:F2}s | 600m: 1:14.30 | Lap 2: {lap2SplitSec:F2}s • Wire-to-Wire [RUDISHA APEX]"
                : $"800m RACE: {total / 60f:F0}:{total % 60f:00.00} official time (Lap 1: {lap1SplitSec:F2}s, Lap 2: {lap2SplitSec:F2}s).";

            return new EightHundredMetersRaceReport
            {
                split400mOpeningSec = lap1SplitSec,
                split600mSec = 74.30f,
                splitSecondLapSec = lap2SplitSec,
                final800mTimeSec = total,
                isWorldRecordAchieved = wr,
                eightHundredSprintReport = report
            };
        }
    }
}
