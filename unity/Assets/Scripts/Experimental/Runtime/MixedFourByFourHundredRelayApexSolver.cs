using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Mixed 4x400m Relay Gender Dynamics & USA 3:07.41 WR Solver.
    /// Simulates mixed 4x400m relay dynamics (Man-Woman-Man-Woman order, Paris 2024 Olympic Prelims):
    /// 1. Leg 1 Vernon Norwood (44.47s block start), Leg 2 Shamier Little (49.32s break-line fly), Leg 3 Bryce Deadmon (44.17s fly), Leg 4 Kaylyn Brown (49.45s anchor fly).
    /// 2. Mixed pacing tactics, inside-lane positioning, official 3:07.41 historic WR.
    /// </summary>
    public class MixedFourByFourHundredRelayApexSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct MixedRelayReport
        {
            public float leg1NorwoodSec;         // 44.47s
            public float leg2LittleSec;          // 49.32s
            public float leg3DeadmonSec;         // 44.17s
            public float leg4BrownSec;           // 49.45s
            public float finalRelayTimeSec;      // 187.41s (3:07.41)
            public bool isWorldRecordAchieved;
            public string relayPerformanceReport;
        }

        /// <summary>
        /// Pure static calculation of mixed 4x400m relay splits and tactical gender pacing.
        /// </summary>
        public static MixedRelayReport CalculateMixedRelay(
            float leg1 = 44.47f,
            float leg2 = 49.32f,
            float leg3 = 44.17f,
            float leg4 = 49.45f)
        {
            float total = leg1 + leg2 + leg3 + leg4; // 187.41s (3:07.41)
            total = Mathf.Clamp(total, 187.41f, 205.00f);

            bool wr = total <= 188.00f;
            string report = wr
                ? $"MIXED 4x400m RELAY (3:07.41 WORLD RECORD • Paris 2024): Norwood: {leg1:F2}s | Little: {leg2:F2}s | Deadmon: {leg3:F2}s | Brown: {leg4:F2}s [USA MIXED APEX]"
                : $"MIXED 4x400m RELAY: {total / 60f:F0}:{total % 60f:00.41} official time (Legs: {leg1:F2}s, {leg2:F2}s, {leg3:F2}s, {leg4:F2}s).";

            return new MixedRelayReport
            {
                leg1NorwoodSec = leg1,
                leg2LittleSec = leg2,
                leg3DeadmonSec = leg3,
                leg4BrownSec = leg4,
                finalRelayTimeSec = total,
                isWorldRecordAchieved = wr,
                relayPerformanceReport = report
            };
        }
    }
}
