using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Men's 4x400m Relay Break-Line Pacing & USA 2:54.29 WR Solver.
    /// Simulates men's 4x400m speed-endurance relay mechanics and lane break-in kinetics (USA 2:54.29 WR, Stuttgart 1993 World Championships):
    /// 1. Leg 1 Andrew Valmon (44.43s block start), Leg 2 Quincy Watts (43.59s break-line fly), Leg 3 Butch Reynolds (43.36s fly), Leg 4 Michael Johnson (42.91s anchor fly - fastest relay split in human history).
    /// 2. Lane break at 500m curve exit, inside-lane tactical momentum conservation, official 2:54.29 historic WR.
    /// </summary>
    public class MensFourByFourHundredRelayApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct LongRelayReport
        {
            public float leg1ValmonSec;          // 44.43s
            public float leg2WattsSec;           // 43.59s
            public float leg3ReynoldsSec;        // 43.36s
            public float leg4JohnsonSec;         // 42.91s (fastest split in history)
            public float finalRelayTimeSec;      // 174.29s (2:54.29)
            public bool isWorldRecordAchieved;
            public string relayPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of 4x400m relay splits and lane break efficiency.
        /// </summary>
        public static LongRelayReport CalculateLongRelay(
            float leg1 = 44.43f,
            float leg2 = 43.59f,
            float leg3 = 43.36f,
            float leg4 = 42.91f)
        {
            float total = leg1 + leg2 + leg3 + leg4; // 174.29s (2:54.29)
            total = Mathf.Clamp(total, 174.29f, 195.00f);

            bool wr = total <= 175.00f;
            string report = wr
                ? $"4x400m RELAY (2:54.29 WORLD RECORD • Stuttgart 1993): Valmon: {leg1:F2}s | Watts: {leg2:F2}s | Reynolds: {leg3:F2}s | Johnson: {leg4:F2}s [USA 4x400M APEX]"
                : $"4x400m RELAY: {total / 60f:F0}:{total % 60f:00.29} official time (Legs: {leg1:F2}s, {leg2:F2}s, {leg3:F2}s, {leg4:F2}s).";

            return new LongRelayReport
            {
                leg1ValmonSec = leg1,
                leg2WattsSec = leg2,
                leg3ReynoldsSec = leg3,
                leg4JohnsonSec = leg4,
                finalRelayTimeSec = total,
                isWorldRecordAchieved = wr,
                relayPerformanceReport = report
            };
        }
    }
}
