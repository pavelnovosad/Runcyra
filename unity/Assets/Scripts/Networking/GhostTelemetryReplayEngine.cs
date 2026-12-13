using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Networking
{
    [Serializable]
    public struct GhostTelemetryFrame
    {
        public float timestampSeconds;
        public float distanceMeters;
        public float speedMps;
        public float torsoAngleDeg;
        public Vector3 worldPosition;
    }

    [Serializable]
    public class GhostRaceData
    {
        public string athleteName;
        public string countryCode;
        public float finalTimeSeconds;
        public float reactionTimeSeconds;
        public string eventName;
        public List<GhostTelemetryFrame> frames = new List<GhostTelemetryFrame>();
    }

    /// <summary>
    /// Master Asynchronous Ghost Telemetry Recording & Playback Engine.
    /// Captures 60Hz telemetry data packets for global leaderboard ghosts,
    /// anti-cheat validation, and real-time ghost avatar playback.
    /// </summary>
    public class GhostTelemetryReplayEngine : MonoBehaviour
    {
        [Header("Ghost Playback Avatar")]
        public GameObject ghostRunnerAvatar;
        public Material ghostHologramMaterial;

        [Header("Recording State")]
        public bool isRecording = false;
        public bool isPlaybackActive = false;
        public GhostRaceData activeRecordingData = new GhostRaceData();
        public GhostRaceData activePlaybackGhostData = new GhostRaceData();

        private float _playbackTimer = 0.0f;
        private int _playbackFrameIndex = 0;

        public void StartRecording(string athleteName, string country, string eventType)
        {
            activeRecordingData = new GhostRaceData
            {
                athleteName = athleteName,
                countryCode = country,
                eventName = eventType,
                frames = new List<GhostTelemetryFrame>()
            };
            isRecording = true;
        }

        public void RecordFrame(float timeSec, float distMeters, float speedMps, float torsoDeg, Vector3 pos)
        {
            if (!isRecording) return;

            activeRecordingData.frames.Add(new GhostTelemetryFrame
            {
                timestampSeconds = timeSec,
                distanceMeters = distMeters,
                speedMps = speedMps,
                torsoAngleDeg = torsoDeg,
                worldPosition = pos
            });
        }

        public void StopRecording(float finalTime, float reactionTime)
        {
            if (!isRecording) return;
            isRecording = false;
            activeRecordingData.finalTimeSeconds = finalTime;
            activeRecordingData.reactionTimeSeconds = reactionTime;
            Debug.Log($"[GhostTelemetryEngine] 💾 Recorded {activeRecordingData.frames.Count} ghost frames! Final Time: {finalTime:F3}s");
        }

        public void LoadAndStartGhostPlayback(GhostRaceData ghostData)
        {
            activePlaybackGhostData = ghostData;
            _playbackTimer = 0.0f;
            _playbackFrameIndex = 0;
            isPlaybackActive = true;

            if (ghostRunnerAvatar != null)
            {
                ghostRunnerAvatar.SetActive(true);
            }
        }

        private void Update()
        {
            if (!isPlaybackActive || activePlaybackGhostData == null || activePlaybackGhostData.frames.Count == 0) return;

            _playbackTimer += Time.deltaTime;

            while (_playbackFrameIndex < activePlaybackGhostData.frames.Count - 1 &&
                   activePlaybackGhostData.frames[_playbackFrameIndex + 1].timestampSeconds <= _playbackTimer)
            {
                _playbackFrameIndex++;
            }

            if (_playbackFrameIndex < activePlaybackGhostData.frames.Count)
            {
                var frame = activePlaybackGhostData.frames[_playbackFrameIndex];
                if (ghostRunnerAvatar != null)
                {
                    ghostRunnerAvatar.transform.position = frame.worldPosition;
                }
            }

            if (_playbackTimer >= activePlaybackGhostData.finalTimeSeconds)
            {
                isPlaybackActive = false;
            }
        }
    }
}
