using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;

namespace RunCyra.Stadium
{
    public class TrainingMinigameUIController : MonoBehaviour
    {
        public System.Action<int> OnGameFinished;

        private RectTransform _mainPanel;
        private TextMeshProUGUI _titleText;
        private TextMeshProUGUI _instructionText;
        private TextMeshProUGUI _roundText;
        private TextMeshProUGUI _scoreText;
        private TextMeshProUGUI _feedbackText;
        private RectTransform _gaugeRect;
        private RectTransform _greenZoneRect;
        private RectTransform _needleRect;
        private Button _tapButton;

        private AudioSource _audioSource;
        private AudioClip _tickClip;
        private AudioClip _hitClip;
        private AudioClip _missClip;

        private int _currentRound = 1;
        private int _totalRounds = 4;
        private int _score = 0;
        private bool _canTap = true;

        private float _needleValue = 0f;
        private float _sweepSpeed = 1.5f;
        private bool _sweepingRight = true;

        private float _greenZoneStart = 0.4f;
        private float _greenZoneEnd = 0.6f;

        private void Start()
        {
            // Make sure we have an EventSystem
            WorldRuntimeEnhancer.EnsureEventSystem();

            // Set up Canvas
            var canvas = gameObject.AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvas.sortingOrder = 999;

            var scaler = gameObject.AddComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920f, 1080f);
            scaler.matchWidthOrHeight = 0.6f;

            gameObject.AddComponent<GraphicRaycaster>();

            _audioSource = gameObject.AddComponent<AudioSource>();
            _tickClip = CreateTickClip();
            _hitClip = CreateHitClip();
            _missClip = CreateMissClip();

            BuildUI();
            StartRound();
        }

        private void BuildUI()
        {
            // Border
            var borderGo = new GameObject("MinigameBorder");
            borderGo.transform.SetParent(transform, false);
            var borderRect = borderGo.AddComponent<RectTransform>();
            borderRect.anchorMin = new Vector2(0.5f, 0.5f);
            borderRect.anchorMax = new Vector2(0.5f, 0.5f);
            borderRect.anchoredPosition = Vector3.zero;
            borderRect.sizeDelta = new Vector2(804f, 504f);
            var borderImg = borderGo.AddComponent<Image>();
            borderImg.color = new Color(1f, 1f, 1f, 0.15f);

            // Panel Background
            var panelGo = new GameObject("MinigamePanel");
            panelGo.transform.SetParent(borderGo.transform, false);
            _mainPanel = panelGo.AddComponent<RectTransform>();
            _mainPanel.anchorMin = Vector2.zero;
            _mainPanel.anchorMax = Vector2.one;
            _mainPanel.offsetMin = new Vector2(2f, 2f);
            _mainPanel.offsetMax = new Vector2(-2f, -2f);
            var panelImg = panelGo.AddComponent<Image>();
            panelImg.color = new Color(0.03f, 0.06f, 0.10f, 0.96f);

            // Title
            var titleGo = new GameObject("Title");
            titleGo.transform.SetParent(_mainPanel, false);
            var titleRect = titleGo.AddComponent<RectTransform>();
            titleRect.anchorMin = new Vector2(0.5f, 1f);
            titleRect.anchorMax = new Vector2(0.5f, 1f);
            titleRect.anchoredPosition = new Vector3(0f, -40f, 0f);
            titleRect.sizeDelta = new Vector2(600f, 50f);
            _titleText = titleGo.AddComponent<TextMeshProUGUI>();
            _titleText.text = "TRÉNINK: REAKČNÍ NAČASOVÁNÍ";
            _titleText.fontSize = 32;
            _titleText.color = new Color(0.96f, 0.68f, 0.18f); // gold
            _titleText.alignment = TextAlignmentOptions.Center;

            // Instructions
            var instrGo = new GameObject("Instructions");
            instrGo.transform.SetParent(_mainPanel, false);
            var instrRect = instrGo.AddComponent<RectTransform>();
            instrRect.anchorMin = new Vector2(0.5f, 1f);
            instrRect.anchorMax = new Vector2(0.5f, 1f);
            instrRect.anchoredPosition = new Vector3(0f, -85f, 0f);
            instrRect.sizeDelta = new Vector2(600f, 30f);
            _instructionText = instrGo.AddComponent<TextMeshProUGUI>();
            _instructionText.text = "Klepni, když je ukazatel v zelené zóně!";
            _instructionText.fontSize = 18;
            _instructionText.color = new Color(0.8f, 0.8f, 0.8f);
            _instructionText.alignment = TextAlignmentOptions.Center;

            // Round & Score info
            var roundGo = new GameObject("RoundInfo");
            roundGo.transform.SetParent(_mainPanel, false);
            var roundRect = roundGo.AddComponent<RectTransform>();
            roundRect.anchorMin = new Vector2(0f, 1f);
            roundRect.anchorMax = new Vector2(0f, 1f);
            roundRect.pivot = new Vector2(0f, 1f);
            roundRect.anchoredPosition = new Vector3(100f, -130f, 0f);
            roundRect.sizeDelta = new Vector2(200f, 40f);
            _roundText = roundGo.AddComponent<TextMeshProUGUI>();
            _roundText.text = "Kolo: 1 / 4";
            _roundText.fontSize = 22;
            _roundText.color = Color.white;
            _roundText.alignment = TextAlignmentOptions.Left;

            var scoreGo = new GameObject("ScoreInfo");
            scoreGo.transform.SetParent(_mainPanel, false);
            var scoreRect = scoreGo.AddComponent<RectTransform>();
            scoreRect.anchorMin = new Vector2(1f, 1f);
            scoreRect.anchorMax = new Vector2(1f, 1f);
            scoreRect.pivot = new Vector2(1f, 1f);
            scoreRect.anchoredPosition = new Vector3(-100f, -130f, 0f);
            scoreRect.sizeDelta = new Vector2(200f, 40f);
            _scoreText = scoreGo.AddComponent<TextMeshProUGUI>();
            _scoreText.text = "Skóre: 0";
            _scoreText.fontSize = 22;
            _scoreText.color = Color.white;
            _scoreText.alignment = TextAlignmentOptions.Right;

            // Gauge Background
            var gaugeGo = new GameObject("GaugeBg");
            gaugeGo.transform.SetParent(_mainPanel, false);
            _gaugeRect = gaugeGo.AddComponent<RectTransform>();
            _gaugeRect.anchorMin = new Vector2(0.5f, 0.5f);
            _gaugeRect.anchorMax = new Vector2(0.5f, 0.5f);
            _gaugeRect.anchoredPosition = new Vector3(0f, 0f, 0f);
            _gaugeRect.sizeDelta = new Vector2(600f, 40f);
            var gaugeImg = gaugeGo.AddComponent<Image>();
            gaugeImg.color = new Color(0.01f, 0.02f, 0.04f, 1.0f);

            // Green Optimal Zone
            var greenGo = new GameObject("GreenZone");
            greenGo.transform.SetParent(_gaugeRect, false);
            _greenZoneRect = greenGo.AddComponent<RectTransform>();
            _greenZoneRect.anchorMin = new Vector2(0f, 0.5f);
            _greenZoneRect.anchorMax = new Vector2(0f, 0.5f);
            _greenZoneRect.pivot = new Vector2(0f, 0.5f);
            var greenImg = greenGo.AddComponent<Image>();
            greenImg.color = new Color(0.18f, 0.8f, 0.25f, 0.75f); // bright neon green

            // Needle
            var needleGo = new GameObject("Needle");
            needleGo.transform.SetParent(_gaugeRect, false);
            _needleRect = needleGo.AddComponent<RectTransform>();
            _needleRect.anchorMin = new Vector2(0f, 0.5f);
            _needleRect.anchorMax = new Vector2(0f, 0.5f);
            _needleRect.pivot = new Vector2(0.5f, 0.5f);
            _needleRect.sizeDelta = new Vector2(8f, 60f);
            var needleImg = needleGo.AddComponent<Image>();
            needleImg.color = new Color(0.95f, 0.45f, 0.05f, 1f); // neon orange

            // Feedback Text
            var feedGo = new GameObject("Feedback");
            feedGo.transform.SetParent(_mainPanel, false);
            var feedRect = feedGo.AddComponent<RectTransform>();
            feedRect.anchorMin = new Vector2(0.5f, 0f);
            feedRect.anchorMax = new Vector2(0.5f, 0f);
            feedRect.anchoredPosition = new Vector3(0f, 120f, 0f);
            feedRect.sizeDelta = new Vector2(600f, 45f);
            _feedbackText = feedGo.AddComponent<TextMeshProUGUI>();
            _feedbackText.text = "";
            _feedbackText.fontSize = 28;
            _feedbackText.alignment = TextAlignmentOptions.Center;

            // Tap Button
            var tapButtonGo = new GameObject("TapButton");
            tapButtonGo.transform.SetParent(_mainPanel, false);
            var tapButtonRect = tapButtonGo.AddComponent<RectTransform>();
            tapButtonRect.anchorMin = new Vector2(0.5f, 0f);
            tapButtonRect.anchorMax = new Vector2(0.5f, 0f);
            tapButtonRect.anchoredPosition = new Vector3(0f, 50f, 0f);
            tapButtonRect.sizeDelta = new Vector2(250f, 55f);
            
            var btnImg = tapButtonGo.AddComponent<Image>();
            btnImg.color = new Color(0.12f, 0.45f, 0.85f, 0.9f);

            _tapButton = tapButtonGo.AddComponent<Button>();
            _tapButton.onClick.AddListener(OnTapScreen);

            var btnTextGo = new GameObject("Label");
            btnTextGo.transform.SetParent(tapButtonGo.transform, false);
            var btnTextRect = btnTextGo.AddComponent<RectTransform>();
            btnTextRect.anchorMin = Vector2.zero;
            btnTextRect.anchorMax = Vector2.one;
            btnTextRect.offsetMin = Vector2.zero;
            btnTextRect.offsetMax = Vector2.zero;
            var btnTxt = btnTextGo.AddComponent<TextMeshProUGUI>();
            btnTxt.text = "KLEPNI!";
            btnTxt.fontSize = 22;
            btnTxt.color = Color.white;
            btnTxt.alignment = TextAlignmentOptions.Center;

            // Apply default fonts
            if (TMP_Settings.defaultFontAsset != null)
            {
                _instructionText.font = TMP_Settings.defaultFontAsset;
                _roundText.font = TMP_Settings.defaultFontAsset;
                _scoreText.font = TMP_Settings.defaultFontAsset;
                _feedbackText.font = TMP_Settings.defaultFontAsset;
                btnTxt.font = TMP_Settings.defaultFontAsset;
            }
        }

        private void Update()
        {
            if (!_canTap) return;

            // Move the needle back and forth
            float step = _sweepSpeed * Time.deltaTime;
            if (_sweepingRight)
            {
                _needleValue += step;
                if (_needleValue >= 1f)
                {
                    _needleValue = 1f;
                    _sweepingRight = false;
                }
            }
            else
            {
                _needleValue -= step;
                if (_needleValue <= 0f)
                {
                    _needleValue = 0f;
                    _sweepingRight = true;
                }
            }

            // Update needle visual position
            _needleRect.anchoredPosition = new Vector3(_needleValue * 600f, 0f, 0f);
        }

        private void StartRound()
        {
            _canTap = true;
            _roundText.text = $"Kolo: {_currentRound} / {_totalRounds}";
            _scoreText.text = $"Skóre: {_score}";
            _feedbackText.text = "";

            // Randomize optimal green zone position
            float zoneWidth = 0.20f;
            _greenZoneStart = Random.Range(0.15f, 1.0f - zoneWidth - 0.15f);
            _greenZoneEnd = _greenZoneStart + zoneWidth;

            // Update green zone visual
            _greenZoneRect.anchoredPosition = new Vector3(_greenZoneStart * 600f, 0f, 0f);
            _greenZoneRect.sizeDelta = new Vector2(zoneWidth * 600f, 40f);

            // Needle start position and speed
            _needleValue = Random.Range(0f, 1f) > 0.5f ? 0f : 1f;
            _sweepingRight = (_needleValue == 0f);
            _sweepSpeed = Random.Range(1.2f, 2.1f);
        }

        private void OnTapScreen()
        {
            if (!_canTap) return;
            _canTap = false;

            // Evaluate
            bool perfect = _needleValue >= _greenZoneStart && _needleValue <= _greenZoneEnd;
            bool good = !perfect && _needleValue >= (_greenZoneStart - 0.08f) && _needleValue <= (_greenZoneEnd + 0.08f);

            if (perfect)
            {
                _score++;
                _feedbackText.text = "PERFEKTNÍ!";
                _feedbackText.color = new Color(0.18f, 0.8f, 0.25f); // green
                if (_audioSource != null && _hitClip != null) _audioSource.PlayOneShot(_hitClip);
            }
            else if (good)
            {
                _score++;
                _feedbackText.text = "DOBRÉ!";
                _feedbackText.color = new Color(0.96f, 0.68f, 0.18f); // gold
                if (_audioSource != null && _hitClip != null) _audioSource.PlayOneShot(_hitClip);
            }
            else
            {
                _feedbackText.text = "MINUL JSI!";
                _feedbackText.color = new Color(0.9f, 0.1f, 0.1f); // red
                if (_audioSource != null && _missClip != null) _audioSource.PlayOneShot(_missClip);
            }

            StartCoroutine(RoundTransitionRoutine());
        }

        private IEnumerator RoundTransitionRoutine()
        {
            yield return new WaitForSeconds(1.0f);

            if (_currentRound < _totalRounds)
            {
                _currentRound++;
                StartRound();
            }
            else
            {
                // Finished!
                _feedbackText.text = $"Trénink dokončen! Skóre: {_score}/4";
                _feedbackText.color = Color.white;
                yield return new WaitForSeconds(1.5f);

                OnGameFinished?.Invoke(_score);
                Destroy(gameObject);
            }
        }

        private AudioClip CreateTickClip()
        {
            int sampleRate = 11025;
            float duration = 0.02f;
            int sampleCount = Mathf.RoundToInt(sampleRate * duration);
            float[] data = new float[sampleCount];
            for (int i = 0; i < sampleCount; i++)
            {
                float t = i / (float)sampleRate;
                data[i] = Mathf.Sin(t * 1500f * Mathf.PI * 2f) * (1f - t / duration) * 0.15f;
            }
            AudioClip clip = AudioClip.Create("GameTick", sampleCount, 1, sampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private AudioClip CreateHitClip()
        {
            int sampleRate = 22050;
            float duration = 0.4f;
            int sampleCount = Mathf.RoundToInt(sampleRate * duration);
            float[] data = new float[sampleCount];
            for (int i = 0; i < sampleCount; i++)
            {
                float t = i / (float)sampleRate;
                float envelope = Mathf.Exp(-6f * t);
                float s = Mathf.Sin(t * 523.25f * Mathf.PI * 2f) +
                          Mathf.Sin(t * 659.25f * Mathf.PI * 2f) +
                          Mathf.Sin(t * 783.99f * Mathf.PI * 2f);
                data[i] = s * envelope * 0.15f;
            }
            AudioClip clip = AudioClip.Create("GameHit", sampleCount, 1, sampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private AudioClip CreateMissClip()
        {
            int sampleRate = 22050;
            float duration = 0.35f;
            int sampleCount = Mathf.RoundToInt(sampleRate * duration);
            float[] data = new float[sampleCount];
            for (int i = 0; i < sampleCount; i++)
            {
                float t = i / (float)sampleRate;
                float envelope = Mathf.Exp(-4f * t);
                float s = Mathf.Sign(Mathf.Sin(t * 120f * Mathf.PI * 2f)) + Random.Range(-0.2f, 0.2f);
                data[i] = s * envelope * 0.12f;
            }
            AudioClip clip = AudioClip.Create("GameMiss", sampleCount, 1, sampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }
    }
}
