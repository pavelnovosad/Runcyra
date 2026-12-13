using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA World Athletics Broadcast Split & Sector Timing Overlay.
    /// Computes sector checkpoint splits, speed traps, and benchmark comparison
    /// for live broadcast TV infobar presentation.
    /// </summary>
    public class BroadcastSplitTimingOverlay : MonoBehaviour
    {
        [System.Serializable]
        public struct SectorSplitData
        {
            public float sectorDistanceMeters;  // e.g. 100m, 200m, 400m
            public float splitTimeSeconds;      // Time reached this checkpoint
            public float sectorSegmentSeconds;  // Time taken for this specific segment
            public float speedKmh;              // Instantaneous speed at gate
            public float deltaVsWrSeconds;      // Negative = faster than WR split
            public bool isFasterThanWR;         // True if green delta
            public string formattedTvBanner;    // Ready-to-render broadcast string
            public Color bannerColor;           // Green / Gold / Red
        }

        [Header("Live Split History")]
        [SerializeField] private List<SectorSplitData> _recordedSplits = new List<SectorSplitData>();

        public IReadOnlyList<SectorSplitData> RecordedSplits => _recordedSplits;

        /// <summary>
        /// Pure static calculation and formatting of a sector split checkpoint.
        /// </summary>
        public static SectorSplitData CreateSectorSplit(
            float sectorDistanceMeters,
            float splitTimeSeconds,
            float previousSplitTimeSeconds,
            float previousSplitDistanceMeters,
            float currentSpeedMps,
            float wrSplitBenchmarkSeconds)
        {
            float segmentDist = sectorDistanceMeters - previousSplitDistanceMeters;
            float segmentTime = splitTimeSeconds - previousSplitTimeSeconds;
            float speedKmh = currentSpeedMps * 3.6f;
            float deltaWR = splitTimeSeconds - wrSplitBenchmarkSeconds;
            bool isFaster = deltaWR <= 0.001f;

            string deltaText = isFaster
                ? $"-{Mathf.Abs(deltaWR):F2}s"
                : $"+{Mathf.Abs(deltaWR):F2}s";

            string formatted = $"SPLIT {sectorDistanceMeters:F0}m | {splitTimeSeconds:F2}s ({deltaText} vs WR) | {speedKmh:F1} km/h";
            Color col = isFaster
                ? new Color(0.18f, 0.80f, 0.44f) // Green
                : (Mathf.Abs(deltaWR) < 0.35f
                    ? new Color(0.95f, 0.77f, 0.06f) // Amber
                    : new Color(0.91f, 0.30f, 0.24f)); // Red

            return new SectorSplitData
            {
                sectorDistanceMeters = sectorDistanceMeters,
                splitTimeSeconds = splitTimeSeconds,
                sectorSegmentSeconds = Mathf.Max(0.01f, segmentTime),
                speedKmh = speedKmh,
                deltaVsWrSeconds = deltaWR,
                isFasterThanWR = isFaster,
                formattedTvBanner = formatted,
                bannerColor = col
            };
        }

        /// <summary>
        /// Returns sector distance checkpoints based on event total distance.
        /// </summary>
        public static float[] GetEventCheckpoints(float totalDistanceMeters)
        {
            if (totalDistanceMeters <= 60.5f) return new[] { 30f, 60f };
            if (totalDistanceMeters <= 100.5f) return new[] { 50f, 100f };
            if (totalDistanceMeters <= 200.5f) return new[] { 100f, 200f };
            if (totalDistanceMeters <= 400.5f) return new[] { 100f, 200f, 300f, 400f };
            if (totalDistanceMeters <= 800.5f) return new[] { 200f, 400f, 600f, 800f };
            if (totalDistanceMeters <= 1500.5f) return new[] { 300f, 700f, 1100f, 1500f };
            return new[] { totalDistanceMeters * 0.25f, totalDistanceMeters * 0.5f, totalDistanceMeters * 0.75f, totalDistanceMeters };
        }

        public void RecordSplit(SectorSplitData split)
        {
            _recordedSplits.Add(split);
        }

        public void ClearSplits()
        {
            _recordedSplits.Clear();
        }
    }
}
