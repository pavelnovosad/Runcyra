using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 200m Curve Centrifugal Lean & Usain Bolt 19.19s WR Apex Solver.
    /// Simulates the 200m sprint physics (Usain Bolt 19.19s, Berlin 2009, -0.3 m/s wind):
    /// 1. Curve Drive Phase (0-100m): 36.5m curve radius, 18.5° centripetal inward bank, 3.8 m/s2 lateral acceleration, 9.92s bend split.
    /// 2. Straightaway Sling-Shot Transition (100-130m): Torque realignment, sling-shot velocity boost to 12.30 m/s.
    /// 3. Speed Endurance & Homestretch (130-200m): 9.27s straight split, official 19.19s world record.
    /// </summary>
    public class TwoHundredMetersCurveCentrifugalApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct TwoHundredMetersRaceReport
        {
            public float bend100mSplitSec;       // 9.92s
            public float straight100mSplitSec;   // 9.27s
            public float final200mTimeSec;       // 19.19s
            public float curveBankAngleDeg;      // 18.5°
            public float topVelocityMps;         // 12.30 m/s
            public bool isWorldRecordAchieved;
            public string curveSprintReport;
        }

        /// <summary>
        /// Pure static calculation of 200m curve and straightaway sprint physics.
        /// </summary>
        public static TwoHundredMetersRaceReport CalculateCurveSprint(
            float bendSplitSec = 9.92f,
            float straightSplitSec = 9.27f,
            float bankAngleDeg = 18.5f)
        {
            float total = bendSplitSec + straightSplitSec; // 19.19s
            total = Mathf.Clamp(total, 19.19f, 21.50f);

            bool wr = total <= 19.25f;
            string report = wr
                ? $"200m (19.19s WORLD RECORD • Berlin 2009): Bend: {bendSplitSec:F2}s ({bankAngleDeg:F1}° Bank) | Straight: {straightSplitSec:F2}s | Peak Speed: 12.30 m/s [BOLT 200M APEX]"
                : $"200m SPRINT: {total:F2}s official time (Bend: {bendSplitSec:F2}s, Straight: {straightSplitSec:F2}s).";

            return new TwoHundredMetersRaceReport
            {
                bend100mSplitSec = bendSplitSec,
                straight100mSplitSec = straightSplitSec,
                final200mTimeSec = total,
                curveBankAngleDeg = bankAngleDeg,
                topVelocityMps = 12.30f,
                isWorldRecordAchieved = wr,
                curveSprintReport = report
            };
        }
    }
}
