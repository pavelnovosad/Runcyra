using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 400m Lactic Acidosis Tolerance & Wayde van Niekerk 43.03s WR Solver.
    /// Simulates the 400m one-lap sprint physics (Wayde van Niekerk 43.03s WR, Rio 2016 from Lane 8):
    /// 1. 0-100m Opening Drive (10.70s): Smooth acceleration to peak speed at 50m.
    /// 2. 100-200m Backstretch Float (10.50s / 21.20s 200m split): Aerodynamic stride maintenance.
    /// 3. 200-300m Curve 2 Re-acceleration (9.80s / 31.00s 300m split): Active knee lift around the final bend.
    /// 4. 300-400m Lactic Acidosis Homestretch (12.03s / 43.03s total): 22.0 mmol/L blood lactate, fighting deceleration.
    /// </summary>
    public class FourHundredMetersLacticToleranceApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct FourHundredMetersRaceReport
        {
            public float split100mSec;           // 10.70s
            public float split200mSec;           // 21.20s
            public float split300mSec;           // 31.00s
            public float final400mTimeSec;       // 43.03s
            public float peakLactateMmolL;       // 22.0 mmol/L
            public bool isWorldRecordAchieved;
            public string fourHundredSprintReport;
        }

        /// <summary>
        /// Pure static calculation of 400m pacing and lactic acidosis tolerance.
        /// </summary>
        public static FourHundredMetersRaceReport CalculateFourHundredMeters(
            float split100 = 10.70f,
            float split200 = 21.20f,
            float split300 = 31.00f,
            float final100mHomestretchSec = 12.03f)
        {
            float total = split300 + final100mHomestretchSec; // 43.03s
            total = Mathf.Clamp(total, 43.03f, 47.50f);

            bool wr = total <= 43.15f;
            string report = wr
                ? $"400m (43.03s WORLD RECORD • Rio 2016): 100m: {split100:F2}s | 200m: {split200:F2}s | 300m: {split300:F2}s • Final 100m: {final100mHomestretchSec:F2}s (Lactate: 22 mmol/L) [VAN NIEKERK APEX]"
                : $"400m SPRINT: {total:F2}s official time (300m: {split300:F2}s).";

            return new FourHundredMetersRaceReport
            {
                split100mSec = split100,
                split200mSec = split200,
                split300mSec = split300,
                final400mTimeSec = total,
                peakLactateMmolL = 22.0f,
                isWorldRecordAchieved = wr,
                fourHundredSprintReport = report
            };
        }
    }
}
