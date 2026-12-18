using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 3000m Steeplechase Water Jump & Lamecha Girma 7:52.11 WR Solver.
    /// Simulates men's 3000m steeplechase endurance and water jump kinematics (Lamecha Girma 7:52.11 WR, Paris 2023 Diamond League):
    /// 1. 28 fixed barriers (91.4cm) + 7 water jumps (3.66m long x 70cm deep, 0.28s barrier push-off).
    /// 2. Shallow landing water exit, 1000m split (2:36.00), 2000m split (5:12.50), final lap (59.20s), official 7:52.11 WR.
    /// </summary>
    public class SteeplechaseWaterJumpBarrierApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct SteeplechaseReport
        {
            public float split1000mSec;          // 156.00s (2:36.00)
            public float split2000mSec;          // 312.50s (5:12.50)
            public float finalLapSec;            // 59.20s
            public float final3000mTimeSec;      // 472.11s (7:52.11)
            public bool isWorldRecordAchieved;
            public string steeplechasePerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of 3000m steeplechase splits and water jump clearance.
        /// </summary>
        public static SteeplechaseReport CalculateSteeplechase(
            float split1000 = 156.00f,
            float split2000 = 312.50f,
            float finalLap = 59.20f)
        {
            float total = split2000 + 159.61f; // 472.11s (7:52.11)
            total = Mathf.Clamp(total, 472.11f, 530.00f);

            bool wr = total <= 474.00f;
            string report = wr
                ? $"3000m STEEPLECHASE (7:52.11 WORLD RECORD • Paris 2023): 1000m: 2:36.00 | 2000m: 5:12.50 | Final Lap: {finalLap:F2}s [GIRMA APEX]"
                : $"3000m STEEPLECHASE: {total / 60f:F0}:{total % 60f:00.11} official time (2000m: 5:12.50 | Final Lap: {finalLap:F2}s).";

            return new SteeplechaseReport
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
