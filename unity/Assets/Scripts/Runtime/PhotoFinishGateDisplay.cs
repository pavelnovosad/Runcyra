using System;
using TMPro;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Electronic Photo-Finish Timing Gate and Real-Time Millisecond Clock Display.
    /// </summary>
    public class PhotoFinishGateDisplay : MonoBehaviour
    {
        [Header("Clock Display")]
        public TMP_Text timerText;
        public TMP_Text windGaugeText;
        public TMP_Text splitText;

        [Header("Timing Gate Lights")]
        public Light finishBeamLight;
        public Renderer laserBeamRenderer;

        private float _elapsedSeconds = 0f;
        private bool _isRunning = false;
        private bool _isFinished = false;

        private void Start()
        {
            ResetClock();
        }

        private void Update()
        {
            if (_isRunning && !_isFinished)
            {
                _elapsedSeconds += Time.deltaTime;
                UpdateDisplay(_elapsedSeconds);
            }
        }

        public void StartClock()
        {
            _elapsedSeconds = 0f;
            _isRunning = true;
            _isFinished = false;
            if (windGaugeText != null)
            {
                windGaugeText.text = "+0.9 m/s";
            }
        }

        public void StopClock(float finalTimeSeconds)
        {
            _elapsedSeconds = finalTimeSeconds;
            _isRunning = false;
            _isFinished = true;
            UpdateDisplay(_elapsedSeconds);

            if (finishBeamLight != null)
            {
                finishBeamLight.color = new Color(0.1f, 1.0f, 0.4f);
                finishBeamLight.intensity = 4.5f;
            }
        }

        public void ResetClock()
        {
            _elapsedSeconds = 0f;
            _isRunning = false;
            _isFinished = false;
            UpdateDisplay(0f);
        }

        private void UpdateDisplay(float seconds)
        {
            if (timerText != null)
            {
                int s = (int)seconds;
                int ms = (int)((seconds - s) * 1000f);
                int hundredths = ms / 10;
                timerText.text = $"{s:00}.{hundredths:00}";
            }
        }
    }
}
