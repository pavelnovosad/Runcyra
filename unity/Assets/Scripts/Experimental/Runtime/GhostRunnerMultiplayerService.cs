using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Bridge
{
    /// <summary>
    /// AAA Ghost Runner Telemetry & Asynchronous PvP Engine.
    /// Samples, interpolates, and renders holographic phantom runners based on friend and rival race recordings,
    /// providing real-time distance radar and live time gap telemetries.
    /// </summary>
    public class GhostRunnerMultiplayerService : MonoBehaviour
    {
        [System.Serializable]
        public struct GhostTelemetryFrame
        {
            public float timestampSec;
            public float trackDistanceMeters;
            public float speedMps;
            public Vector3 worldPosition;
        }

        [System.Serializable]
        public struct GhostRaceRecording
        {
            public string athleteId;
            public string athleteName;
            public string eventName;
            public float finalTimeSec;
            public List<GhostTelemetryFrame> frames;
        }

        [System.Serializable]
        public struct LiveGhostGapTelemetry
        {
            public float distanceGapMeters;    // Positive = player leads, Negative = ghost leads
            public float timeGapSeconds;
            public bool isPlayerWinning;
            public float ghostCurrentSpeedKmh;
            public string radarBannerText;
        }

        /// <summary>
        /// Pure static interpolation of ghost position at current elapsed time.
        /// </summary>
        public static float SampleGhostDistance(GhostRaceRecording recording, float elapsedTimeSec)
        {
            if (recording.frames == null || recording.frames.Count == 0)
            {
                return 0f;
            }

            if (elapsedTimeSec <= recording.frames[0].timestampSec)
            {
                return recording.frames[0].trackDistanceMeters;
            }

            if (elapsedTimeSec >= recording.frames[^1].timestampSec)
            {
                return recording.frames[^1].trackDistanceMeters;
            }

            // Binary search or linear search between frames
            for (int i = 0; i < recording.frames.Count - 1; i++)
            {
                var f0 = recording.frames[i];
                var f1 = recording.frames[i + 1];

                if (elapsedTimeSec >= f0.timestampSec && elapsedTimeSec <= f1.timestampSec)
                {
                    float t = (elapsedTimeSec - f0.timestampSec) / Mathf.Max(0.001f, f1.timestampSec - f0.timestampSec);
                    return Mathf.Lerp(f0.trackDistanceMeters, f1.trackDistanceMeters, t);
                }
            }

            return recording.frames[^1].trackDistanceMeters;
        }

        /// <summary>
        /// Pure static calculation of distance and time gap relative to ghost.
        /// </summary>
        public static LiveGhostGapTelemetry CalculateGhostGap(
            float playerDistanceMeters,
            float playerSpeedMps,
            float ghostDistanceMeters,
            string ghostAthleteName)
        {
            float distGap = playerDistanceMeters - ghostDistanceMeters;
            bool playerLeads = distGap >= 0f;

            float effectiveSpeed = Mathf.Max(playerSpeedMps, 8.0f);
            float timeGap = distGap / effectiveSpeed;

            string banner;
            if (playerLeads)
            {
                banner = $"LEAD: +{Mathf.Abs(distGap):F1}m (+{Mathf.Abs(timeGap):F2}s vs {ghostAthleteName})";
            }
            else
            {
                banner = $"CHASE: -{Mathf.Abs(distGap):F1}m (-{Mathf.Abs(timeGap):F2}s vs {ghostAthleteName})";
            }

            return new LiveGhostGapTelemetry
            {
                distanceGapMeters = distGap,
                timeGapSeconds = timeGap,
                isPlayerWinning = playerLeads,
                ghostCurrentSpeedKmh = effectiveSpeed * 3.6f,
                radarBannerText = banner
            };
        }
    }
}
