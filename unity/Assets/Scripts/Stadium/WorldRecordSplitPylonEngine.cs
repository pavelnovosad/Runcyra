using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class SplitTimeGateData
    {
        public float distanceMeters;
        public float worldRecordSplitSeconds; // Usain Bolt 9.58s splits
        public float athleteSplitSeconds;
        public float splitDeltaSeconds; // Negative = Ahead of WR!
    }

    /// <summary>
    /// Master World Record Split-Time Holographic Profiler Engine.
    /// Manages 10-meter interval timing gates, compares live athlete velocity
    /// against Usain Bolt's 9.58s benchmark, and feeds the 6.5m trackside OLED pylon.
    /// </summary>
    public class WorldRecordSplitPylonEngine : MonoBehaviour
    {
        public static WorldRecordSplitPylonEngine Instance { get; private set; }

        [Header("Official 100m World Record (9.58s) Benchmark Splits")]
        public List<SplitTimeGateData> splitGates = new List<SplitTimeGateData>()
        {
            new SplitTimeGateData { distanceMeters = 10f, worldRecordSplitSeconds = 1.88f },
            new SplitTimeGateData { distanceMeters = 20f, worldRecordSplitSeconds = 2.88f },
            new SplitTimeGateData { distanceMeters = 30f, worldRecordSplitSeconds = 3.78f },
            new SplitTimeGateData { distanceMeters = 40f, worldRecordSplitSeconds = 4.64f },
            new SplitTimeGateData { distanceMeters = 50f, worldRecordSplitSeconds = 5.47f },
            new SplitTimeGateData { distanceMeters = 60f, worldRecordSplitSeconds = 6.29f }, // 0.82s 10m split (43.9 km/h)
            new SplitTimeGateData { distanceMeters = 70f, worldRecordSplitSeconds = 7.10f },
            new SplitTimeGateData { distanceMeters = 80f, worldRecordSplitSeconds = 7.92f },
            new SplitTimeGateData { distanceMeters = 90f, worldRecordSplitSeconds = 8.75f },
            new SplitTimeGateData { distanceMeters = 100f, worldRecordSplitSeconds = 9.58f }
        };

        [Header("Live Race Split State")]
        public int lastPassedGateIndex = -1;
        public float currentSplitDelta = 0.0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void OnAthleteCrossedSplitDistance(float distance, float liveTime)
        {
            for (int i = 0; i < splitGates.Count; i++)
            {
                if (distance >= splitGates[i].distanceMeters && i > lastPassedGateIndex)
                {
                    lastPassedGateIndex = i;
                    splitGates[i].athleteSplitSeconds = liveTime;
                    splitGates[i].splitDeltaSeconds = liveTime - splitGates[i].worldRecordSplitSeconds;
                    currentSplitDelta = splitGates[i].splitDeltaSeconds;

                    string deltaPrefix = (currentSplitDelta < 0) ? "🟢 -" : "🔴 +";
                    Debug.Log($"[WRSplits] ⚡ Mezičas {splitGates[i].distanceMeters:F0}m: {liveTime:F2}s | Delta WR: {deltaPrefix}{Mathf.Abs(currentSplitDelta):F2}s");
                    break;
                }
            }
        }
    }
}
