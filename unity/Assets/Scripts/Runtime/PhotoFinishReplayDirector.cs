using System.Collections;
using UnityEngine;

namespace RunCyra.Cinematics
{
    /// <summary>
    /// Ultra-Slow-Motion Photo-Finish Matrix Replay Camera Director.
    /// Captures the decisive chest dip crossing the finish line at 0.1x speed
    /// with dynamic camera orbit and millisecond photo-finish precision.
    /// </summary>
    public class PhotoFinishReplayDirector : MonoBehaviour
    {
        [Header("Replay Camera")]
        public UnityEngine.Camera replayCamera;
        public Transform finishLineFocusPoint;

        [Header("Slow-Motion Dynamics")]
        [Range(0.02f, 0.5f)]
        public float slowMotionTimeScale = 0.12f;
        public float replayDurationRealSeconds = 4.5f;

        private bool _isReplayActive = false;

        public void TriggerPhotoFinishReplay(Vector3 finishCrossingPosition)
        {
            if (_isReplayActive) return;
            StartCoroutine(ReplaySequenceRoutine(finishCrossingPosition));
        }

        private IEnumerator ReplaySequenceRoutine(Vector3 finishCrossingPosition)
        {
            _isReplayActive = true;
            Time.timeScale = slowMotionTimeScale;
            Time.fixedDeltaTime = 0.02f * Time.timeScale;

            if (replayCamera != null)
            {
                replayCamera.gameObject.SetActive(true);
                replayCamera.transform.position = finishCrossingPosition + new Vector3(8f, 1.4f, 0.5f);
                replayCamera.transform.LookAt(finishCrossingPosition + new Vector3(0f, 1.2f, 0f));
            }

            float elapsed = 0f;
            while (elapsed < replayDurationRealSeconds)
            {
                elapsed += Time.unscaledDeltaTime;
                if (replayCamera != null)
                {
                    // Gentle tracking sweep
                    replayCamera.transform.position += new Vector3(0f, 0.05f * Time.unscaledDeltaTime, 0.8f * Time.unscaledDeltaTime);
                    replayCamera.transform.LookAt(finishCrossingPosition + new Vector3(0f, 1.2f, 0f));
                }
                yield return null;
            }

            // Restore standard time
            Time.timeScale = 1.0f;
            Time.fixedDeltaTime = 0.02f;
            if (replayCamera != null)
            {
                replayCamera.gameObject.SetActive(false);
            }
            _isReplayActive = false;
        }
    }
}
