using System;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

namespace RunCyra.UI
{
    /// <summary>
    /// Master Broadcast TV Watermark & Station Bug Director.
    /// Manages upper-corner live event logos, timing sponsor badges (OMEGA),
    /// and red recording/replay tags during slow-motion highlights.
    /// </summary>
    public class BroadcastWatermarkDirector : MonoBehaviour
    {
        [Header("Broadcast Bug Elements")]
        public GameObject liveEventLogo;
        public TMP_Text liveBadgeText;
        public GameObject timingSponsorBadge;

        [Header("Replay Watermark Elements")]
        public GameObject replayBugRoot;
        public TMP_Text replayFpsText;
        public Image pulsingRedDot;

        private void Start()
        {
            SetLiveMode(true);
            SetReplayMode(false);
        }

        private void Update()
        {
            if (replayBugRoot != null && replayBugRoot.activeSelf && pulsingRedDot != null)
            {
                float alpha = 0.5f + 0.5f * Mathf.Sin(Time.unscaledTime * 5.0f);
                Color c = pulsingRedDot.color;
                c.a = alpha;
                pulsingRedDot.color = c;
            }
        }

        public void SetLiveMode(bool isLive)
        {
            if (liveEventLogo != null) liveEventLogo.SetActive(isLive);
            if (liveBadgeText != null) liveBadgeText.text = "● LIVE";
        }

        public void SetReplayMode(bool isReplay)
        {
            if (replayBugRoot != null) replayBugRoot.SetActive(isReplay);
            if (liveEventLogo != null) liveEventLogo.SetActive(!isReplay);
            if (replayFpsText != null) replayFpsText.text = "REPLAY / 1000 FPS SUPER SLOW-MO";
        }
    }
}
