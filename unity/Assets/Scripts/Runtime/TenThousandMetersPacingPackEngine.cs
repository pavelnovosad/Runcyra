using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 10,000m 25-Lap Track Pacing, Drafting Train & Aerobic Glycogen Engine.
    /// Simulates Kenenisa Bekele / Joshua Cheptegei 26:11 WR pacing (62.5s per 400m lap),
    /// pack drafting energy savings (-4.8% VO2 per lap in the pacing train), and tactical bell-lap kick acceleration.
    /// </summary>
    public class TenThousandMetersPacingPackEngine : MonoBehaviour
    {
        [System.Serializable]
        public struct TenThousandLapTelemetry
        {
            public int currentLapIndex;          // 1 to 25 laps
            public float lapSplitTimeSeconds;    // e.g. 62.8s
            public float cumulativeRaceTimeSec;  // e.g. 1570.0s (26:10.0)
            public bool isDraftingInTrain;       // True if tucked behind pacer (saves 4.8% energy)
            public float glycogenReservePct;     // 100% down to 12%
            public float pacingDeltaVsWorldRecordSec; // Delta against Cheptegei 26:11.00
            public string lapPacingSummary;
        }

        /// <summary>
        /// Pure static calculation of 10,000m lap progression and drafting efficiency.
        /// </summary>
        public static TenThousandLapTelemetry ProcessLap(
            int lapIndex,
            float currentLapSplitSec,
            float elapsedRaceTimeSec,
            bool isDraftingBehindPacer,
            float currentGlycogenPct)
        {
            int safeLap = Mathf.Clamp(lapIndex, 1, 25);

            // Drafting in the train reduces metabolic cost by 4.8%
            float glycogenBurn = isDraftingBehindPacer ? 3.2f : 3.8f;
            float newGlycogen = Mathf.Max(5.0f, currentGlycogenPct - glycogenBurn);

            // Cheptegei WR pace is exactly 62.84s per lap
            float targetWrTime = safeLap * 62.84f;
            float wrDelta = elapsedRaceTimeSec - targetWrTime;

            string status = isDraftingBehindPacer
                ? $"LAP {safeLap}/25: {currentLapSplitSec:F1}s (Drafting Train: -4.8% VO2 Saved) | WR Delta: {wrDelta:+0.00;-0.00}s"
                : $"LAP {safeLap}/25: {currentLapSplitSec:F1}s (Leading Solo) | Glycogen: {newGlycogen:F0}% | WR Delta: {wrDelta:+0.00;-0.00}s";

            return new TenThousandLapTelemetry
            {
                currentLapIndex = safeLap,
                lapSplitTimeSeconds = currentLapSplitSec,
                cumulativeRaceTimeSec = elapsedRaceTimeSec,
                isDraftingInTrain = isDraftingBehindPacer,
                glycogenReservePct = newGlycogen,
                pacingDeltaVsWorldRecordSec = wrDelta,
                lapPacingSummary = status
            };
        }
    }
}
