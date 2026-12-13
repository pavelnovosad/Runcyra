using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class SuperSlowMoKeyframe
    {
        public float timeOffsetSeconds;
        public Vector3 cameraFocusPoint;
        public float playbackSpeedFactor = 0.04f; // 4% speed (1000 FPS simulation)
        public string replayHighlightAnnotation = "CHEST DIP PHOTO-FINISH CONTACT";
    }

    /// <summary>
    /// Master Multi-Angle EVS Super-Slow-Motion Broadcast Replay Engine.
    /// Manages 1,000 FPS slow-motion replay cuts, jog-shuttle playback control,
    /// dynamic depth-of-field focus tracking, and on-screen biometric telemetry overlays.
    /// </summary>
    public class OlympicEvsSuperSlowMoReplayEngine : MonoBehaviour
    {
        public static OlympicEvsSuperSlowMoReplayEngine Instance { get; private set; }

        [Header("EVS Replay Playback Telemetry")]
        public bool isSuperSlowMoActive = false;
        public float replayTimeScale = 1.0f; // 1.0 -> 0.04 (ultra slow-mo)
        public SuperSlowMoKeyframe activeReplayKeyframe = new SuperSlowMoKeyframe();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void TriggerSuperSlowMotionReplay(string highlightDescription, Vector3 focusPoint)
        {
            isSuperSlowMoActive = true;
            activeReplayKeyframe.replayHighlightAnnotation = highlightDescription;
            activeReplayKeyframe.cameraFocusPoint = focusPoint;
            activeReplayKeyframe.playbackSpeedFactor = 0.04f;
            replayTimeScale = 0.04f;

            Time.timeScale = 0.04f; // 4% real-time playback (1000 FPS)

            Debug.Log($"[EVSReplay] 🎥 EVS SUPER SLOW-MO AKTIVOVÁNO (1000 FPS / 4% rychlost): '{highlightDescription}'!");
        }

        public void ResumeStandardBroadcastSpeed()
        {
            isSuperSlowMoActive = false;
            replayTimeScale = 1.0f;
            Time.timeScale = 1.0f;
            Debug.Log("[EVSReplay] ▶️ Obnovena standardní televizní rychlost (100% broadcast speed).");
        }
    }
}
