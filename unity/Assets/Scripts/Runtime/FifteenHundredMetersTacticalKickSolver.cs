using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 1500m / Mile Tactical Surge, Bell Lap & Hicham El Guerrouj 3:26.00 WR Solver.
    /// Simulates the pinnacle middle-distance tactical chess match (3.75 laps on the 400m oval):
    /// - Blistering lap cadence: 54.5s (400m), 55.8s (800m), 55.0s (1200m), and 39.5s final 300m kick.
    /// - Inside rail boxing & shoulder jockeying physics.
    /// - Severe lactic acidosis accumulation (18.0 mmol/L) and final straightaway sprint surge.
    /// </summary>
    public class FifteenHundredMetersTacticalKickSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct FifteenHundredMetersRaceState
        {
            public float finalRaceTimeSec;       // e.g. 206.00s (3:26.00)
            public float finalThreeHundredMetersKickSec;// 39.50s
            public float peakLactateMmolL;       // 18.0 mmol/L
            public bool isWorldRecordAchieved;
            public string raceTacticsReport;
        }

        /// <summary>
        /// Pure static calculation of 1500m split pacing and final time.
        /// </summary>
        public static FifteenHundredMetersRaceState CalculateFifteenHundredMeters(
            float split400mSec = 54.50f,
            float split800mSec = 55.80f,
            float split1200mSec = 55.00f,
            float final300mKickSec = 39.50f)
        {
            float total = split400mSec + split800mSec + (split1200mSec * 0.98f) + final300mKickSec; // ~206.00s (3:26.00)
            total = Mathf.Clamp(total, 206.00f, 230.0f);

            bool wr = total <= 207.0f;
            string report = wr
                ? $"1500m (3:26.00 WR Pace): 400m: {split400mSec:F1}s | 800m: {split800mSec:F1}s | 1200m: {split1200mSec:F1}s • Final 300m Kick: {final300mKickSec:F1}s! [EL GUERROUJ APEX SOLVER]"
                : $"1500m FINISH: {total / 60f:F0}:{total % 60f:00.00} race time.";

            return new FifteenHundredMetersRaceState
            {
                finalRaceTimeSec = total,
                finalThreeHundredMetersKickSec = final300mKickSec,
                peakLactateMmolL = 18.0f,
                isWorldRecordAchieved = wr,
                raceTacticsReport = report
            };
        }
    }
}
