using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;
using RunCyra;
using RunCyra.Career;
using RunCyra.Discipline;

public enum ReplayCameraView
{
    BroadcastTV,   // TV: Televizní široký záběr z broadcast věže
    AthleteFollow, // Atleta: Těsný dynamický pohled za ramenem atleta
    TracksideRail  // Dráha: Nízký úhel přímo u povrchu dráhy / u cílové čáry
}

public partial class StadiumRaceController
{
    // ── Replay Multi-Camera & Playback State ──────────────────────────────────
    private ReplayCameraView _currentReplayCameraView = ReplayCameraView.BroadcastTV;
    private float _replayPlaybackSpeed = 0.35f;
    private bool _isReplayPaused = false;
    private readonly RaceReplayRecorder _customLoadedRecorder = new RaceReplayRecorder();
    private bool _isPlayingCustomReplay = false;

    // ── Photo Finish State ───────────────────────────────────────────────────
    private bool _isLastRacePhotoFinish = false;
    private float _photoFinishMarginSeconds = 0f;
    private float _photoFinishOpponentTime = 0f;
    private GameObject _photoFinishBanner;
    private TMP_Text _photoFinishMarginText;
    private TMP_Text _photoFinishDetailText;

    // ── Replay Control HUD ───────────────────────────────────────────────────
    private GameObject _replayControlBar;
    private TMP_Text _replaySpeedLabel;
    private TMP_Text _replayPauseLabel;
    private Image _replayCamTvImg;
    private Image _replayCamAthleteImg;
    private Image _replayCamTrackImg;

    // ── Replay Manager UI Panel ──────────────────────────────────────────────
    private GameObject _replaysManagerPanel;
    private Transform _replaysListContainer;
    private TMP_Text _replaysStatusText;
    private Button _saveCurrentReplayButton;
    private Button _savedReplaysButton;

    // Public properties for testing & external inspection
    public bool IsLastRacePhotoFinish => _isLastRacePhotoFinish;
    public float PhotoFinishMarginSeconds => _photoFinishMarginSeconds;
    public float PhotoFinishOpponentTime => _photoFinishOpponentTime;
    public ReplayCameraView CurrentReplayCameraView => _currentReplayCameraView;

    public void SetReplayCameraView(ReplayCameraView view)
    {
        _currentReplayCameraView = view;
        UpdateReplayCameraButtonsUI();
        UpdateRaceCamera(true);
    }

    private void LoadPersonalBestReplay()
    {
        _pbRecorder.Reset();
        if (_currentDiscipline == null) return;
        string fileName = "pb_run_" + _currentDiscipline.Name.Replace(" ", "_") + ".json";
        string path = System.IO.Path.Combine(Application.persistentDataPath, fileName);
        if (System.IO.File.Exists(path))
        {
            _pbRecorder.LoadFromJson(path);
        }
    }

    private void BuildFinishPanel(Transform parent)
    {
        _finishPanel = CreatePanel(parent, "FinishPanel", new Color(0.03f, 0.07f, 0.11f, 0.88f));
        var finishRect = _finishPanel.GetComponent<RectTransform>();
        finishRect.anchorMin = new Vector2(0.28f, 0.20f);
        finishRect.anchorMax = new Vector2(0.72f, 0.65f);
        finishRect.offsetMin = Vector2.zero;
        finishRect.offsetMax = Vector2.zero;

        _finishHeaderGlow = CreatePanel(_finishPanel.transform, "FinishHeaderGlow", new Color(0.08f, 0.82f, 0.98f, 0.24f));
        var headerRect = _finishHeaderGlow.GetComponent<RectTransform>();
        headerRect.anchorMin = new Vector2(0.04f, 0.84f);
        headerRect.anchorMax = new Vector2(0.96f, 0.96f);
        headerRect.offsetMin = Vector2.zero;
        headerRect.offsetMax = Vector2.zero;

        _finishMedalStripe = CreatePanel(_finishPanel.transform, "FinishMedalStripe", new Color(0.96f, 0.68f, 0.18f, 0.92f));
        var medalRect = _finishMedalStripe.GetComponent<RectTransform>();
        medalRect.anchorMin = new Vector2(0.04f, 0.77f);
        medalRect.anchorMax = new Vector2(0.96f, 0.82f);
        medalRect.offsetMin = Vector2.zero;
        medalRect.offsetMax = Vector2.zero;

        _finishText = CreateText(_finishPanel.transform, "FinishText", "Finish", 24, TextAnchor.MiddleCenter);
        Stretch(_finishText.rectTransform, 20f, 20f, 20f, 130f);

        // Row 1: Core Action Buttons
        var retryButton = CreateButton(_finishPanel.transform, "RetryButton", "Run Again", new Color(0.18f, 0.62f, 0.93f, 1f), 17);
        var retryRect = retryButton.GetComponent<RectTransform>();
        retryRect.anchorMin = new Vector2(0.05f, 0.18f);
        retryRect.anchorMax = new Vector2(0.33f, 0.33f);
        retryRect.offsetMin = Vector2.zero;
        retryRect.offsetMax = Vector2.zero;
        retryButton.onClick.AddListener(StartRace);

        var replayButton = CreateButton(_finishPanel.transform, "ReplayButton", "Replay", new Color(0.20f, 0.72f, 0.96f, 1f), 17);
        var replayRect = replayButton.GetComponent<RectTransform>();
        replayRect.anchorMin = new Vector2(0.36f, 0.18f);
        replayRect.anchorMax = new Vector2(0.64f, 0.33f);
        replayRect.offsetMin = Vector2.zero;
        replayRect.offsetMax = Vector2.zero;
        replayButton.onClick.AddListener(StartFinishReplay);
        _replayButton = replayButton;

        var campusButton = CreateButton(_finishPanel.transform, "CampusButton", "Campus", new Color(0.18f, 0.20f, 0.26f, 1f), 17);
        var campusRect = campusButton.GetComponent<RectTransform>();
        campusRect.anchorMin = new Vector2(0.67f, 0.18f);
        campusRect.anchorMax = new Vector2(0.95f, 0.33f);
        campusRect.offsetMin = Vector2.zero;
        campusRect.offsetMax = Vector2.zero;
        campusButton.onClick.AddListener(() => StartCoroutine(LoadCampusAsync()));

        // Row 2: Replay Management Buttons
        _saveCurrentReplayButton = CreateButton(_finishPanel.transform, "SaveReplayBtn", "Uložit Replay", new Color(0.12f, 0.45f, 0.35f, 1f), 15);
        var saveRect = _saveCurrentReplayButton.GetComponent<RectTransform>();
        saveRect.anchorMin = new Vector2(0.12f, 0.04f);
        saveRect.anchorMax = new Vector2(0.46f, 0.15f);
        saveRect.offsetMin = Vector2.zero;
        saveRect.offsetMax = Vector2.zero;
        _saveCurrentReplayButton.onClick.AddListener(SaveCurrentRunReplay);

        _savedReplaysButton = CreateButton(_finishPanel.transform, "SavedReplaysBtn", "Archiv Replayů", new Color(0.25f, 0.30f, 0.42f, 1f), 15);
        var replaysRect = _savedReplaysButton.GetComponent<RectTransform>();
        replaysRect.anchorMin = new Vector2(0.54f, 0.04f);
        replaysRect.anchorMax = new Vector2(0.88f, 0.15f);
        replaysRect.offsetMin = Vector2.zero;
        replaysRect.offsetMax = Vector2.zero;
        _savedReplaysButton.onClick.AddListener(OpenReplaysManager);

        // Build supporting UI panels
        BuildPhotoFinishBanner(parent);
        BuildReplayControlBar(parent);
        BuildReplaysManagerPanel(parent);

        HideFinishPanel();
    }

    private void BuildPhotoFinishBanner(Transform parent)
    {
        var panelImage = CreatePanel(parent, "PhotoFinishBanner", new Color(0.04f, 0.08f, 0.14f, 0.95f));
        _photoFinishBanner = panelImage.gameObject;
        var rect = _photoFinishBanner.GetComponent<RectTransform>();
        rect.anchorMin = new Vector2(0.24f, 0.70f);
        rect.anchorMax = new Vector2(0.76f, 0.88f);
        rect.offsetMin = Vector2.zero;
        rect.offsetMax = Vector2.zero;

        // Accent strip
        var strip = CreatePanel(_photoFinishBanner.transform, "AccentStrip", new Color(0.98f, 0.28f, 0.18f, 0.95f));
        var stripRect = strip.GetComponent<RectTransform>();
        stripRect.anchorMin = new Vector2(0.01f, 0.88f);
        stripRect.anchorMax = new Vector2(0.99f, 0.96f);
        stripRect.offsetMin = Vector2.zero;
        stripRect.offsetMax = Vector2.zero;

        var title = CreateText(_photoFinishBanner.transform, "PhotoFinishTitle", "PHOTO FINISH — CÍLOVÁ FOTOGRAFIE", 18, TextAnchor.MiddleCenter);
        Stretch(title.rectTransform, 10f, 10f, 12f, 54f);
        title.color = new Color(0.98f, 0.82f, 0.22f, 1f);

        _photoFinishMarginText = CreateText(_photoFinishBanner.transform, "MarginText", "ROZDÍL: +0.02s", 22, TextAnchor.MiddleCenter);
        Stretch(_photoFinishMarginText.rectTransform, 10f, 10f, 40f, 26f);
        _photoFinishMarginText.color = new Color(0.18f, 0.95f, 0.42f, 1f);

        _photoFinishDetailText = CreateText(_photoFinishBanner.transform, "DetailText", "1. Místo vs 2. Místo", 14, TextAnchor.MiddleCenter);
        Stretch(_photoFinishDetailText.rectTransform, 10f, 10f, 68f, 6f);
        _photoFinishDetailText.color = new Color(0.75f, 0.85f, 0.95f, 0.9f);

        _photoFinishBanner.SetActive(false);
    }

    private void BuildReplayControlBar(Transform parent)
    {
        var barImage = CreatePanel(parent, "ReplayControlBar", new Color(0.02f, 0.05f, 0.09f, 0.90f));
        _replayControlBar = barImage.gameObject;
        var barRect = _replayControlBar.GetComponent<RectTransform>();
        barRect.anchorMin = new Vector2(0.15f, 0.03f);
        barRect.anchorMax = new Vector2(0.85f, 0.13f);
        barRect.offsetMin = Vector2.zero;
        barRect.offsetMax = Vector2.zero;

        // Camera Views
        var tvBtn = CreateButton(_replayControlBar.transform, "CamTvBtn", "TV CAM", new Color(0.12f, 0.48f, 0.65f, 0.95f), 14);
        var tvRect = tvBtn.GetComponent<RectTransform>();
        tvRect.anchorMin = new Vector2(0.02f, 0.15f);
        tvRect.anchorMax = new Vector2(0.18f, 0.85f);
        tvRect.offsetMin = Vector2.zero;
        tvRect.offsetMax = Vector2.zero;
        tvBtn.onClick.AddListener(() => SetReplayCameraView(ReplayCameraView.BroadcastTV));
        _replayCamTvImg = tvBtn.GetComponent<Image>();

        var athleteBtn = CreateButton(_replayControlBar.transform, "CamAthleteBtn", "ATLETA", new Color(0.18f, 0.22f, 0.30f, 0.95f), 14);
        var athleteRect = athleteBtn.GetComponent<RectTransform>();
        athleteRect.anchorMin = new Vector2(0.20f, 0.15f);
        athleteRect.anchorMax = new Vector2(0.36f, 0.85f);
        athleteRect.offsetMin = Vector2.zero;
        athleteRect.offsetMax = Vector2.zero;
        athleteBtn.onClick.AddListener(() => SetReplayCameraView(ReplayCameraView.AthleteFollow));
        _replayCamAthleteImg = athleteBtn.GetComponent<Image>();

        var trackBtn = CreateButton(_replayControlBar.transform, "CamTrackBtn", "DRÁHA", new Color(0.18f, 0.22f, 0.30f, 0.95f), 14);
        var trackRect = trackBtn.GetComponent<RectTransform>();
        trackRect.anchorMin = new Vector2(0.38f, 0.15f);
        trackRect.anchorMax = new Vector2(0.54f, 0.85f);
        trackRect.offsetMin = Vector2.zero;
        trackRect.offsetMax = Vector2.zero;
        trackBtn.onClick.AddListener(() => SetReplayCameraView(ReplayCameraView.TracksideRail));
        _replayCamTrackImg = trackBtn.GetComponent<Image>();

        // Playback Speed Toggle
        var speedBtn = CreateButton(_replayControlBar.transform, "SpeedBtn", "0.35x", new Color(0.25f, 0.30f, 0.42f, 0.95f), 14);
        var speedRect = speedBtn.GetComponent<RectTransform>();
        speedRect.anchorMin = new Vector2(0.57f, 0.15f);
        speedRect.anchorMax = new Vector2(0.69f, 0.85f);
        speedRect.offsetMin = Vector2.zero;
        speedRect.offsetMax = Vector2.zero;
        _replaySpeedLabel = speedBtn.transform.Find("Label")?.GetComponent<TMP_Text>();
        speedBtn.onClick.AddListener(CycleReplayPlaybackSpeed);

        // Pause/Play
        var pauseBtn = CreateButton(_replayControlBar.transform, "PauseBtn", "PAUZA", new Color(0.35f, 0.25f, 0.42f, 0.95f), 14);
        var pRect = pauseBtn.GetComponent<RectTransform>();
        pRect.anchorMin = new Vector2(0.71f, 0.15f);
        pRect.anchorMax = new Vector2(0.83f, 0.85f);
        pRect.offsetMin = Vector2.zero;
        pRect.offsetMax = Vector2.zero;
        _replayPauseLabel = pauseBtn.transform.Find("Label")?.GetComponent<TMP_Text>();
        pauseBtn.onClick.AddListener(ToggleReplayPause);

        // Stop Replay
        var stopBtn = CreateButton(_replayControlBar.transform, "StopBtn", "UKONČIT", new Color(0.75f, 0.22f, 0.22f, 0.95f), 14);
        var sRect = stopBtn.GetComponent<RectTransform>();
        sRect.anchorMin = new Vector2(0.85f, 0.15f);
        sRect.anchorMax = new Vector2(0.98f, 0.85f);
        sRect.offsetMin = Vector2.zero;
        sRect.offsetMax = Vector2.zero;
        stopBtn.onClick.AddListener(StopReplayPlayback);

        _replayControlBar.SetActive(false);
    }

    private void BuildReplaysManagerPanel(Transform parent)
    {
        var panelImage = CreatePanel(parent, "ReplaysManagerPanel", new Color(0.02f, 0.05f, 0.09f, 0.96f));
        _replaysManagerPanel = panelImage.gameObject;
        var rect = _replaysManagerPanel.GetComponent<RectTransform>();
        rect.anchorMin = new Vector2(0.20f, 0.12f);
        rect.anchorMax = new Vector2(0.80f, 0.88f);
        rect.offsetMin = Vector2.zero;
        rect.offsetMax = Vector2.zero;

        // Title
        var title = CreateText(_replaysManagerPanel.transform, "Title", "ARCHIV REPLAYŮ / REPLAY MANAGER", 22, TextAnchor.UpperCenter);
        Stretch(title.rectTransform, 20f, 20f, 15f, 500f);
        title.color = new Color(0.00f, 0.85f, 1.00f, 1f);

        _replaysStatusText = CreateText(_replaysManagerPanel.transform, "StatusText", "", 15, TextAnchor.UpperCenter);
        Stretch(_replaysStatusText.rectTransform, 20f, 20f, 48f, 470f);
        _replaysStatusText.color = new Color(0.6f, 0.75f, 0.9f, 0.9f);

        // Container for replay entries
        var containerGo = new GameObject("ReplaysContainer");
        containerGo.transform.SetParent(_replaysManagerPanel.transform, false);
        var contRect = containerGo.AddComponent<RectTransform>();
        contRect.anchorMin = new Vector2(0.04f, 0.14f);
        contRect.anchorMax = new Vector2(0.96f, 0.88f);
        contRect.offsetMin = Vector2.zero;
        contRect.offsetMax = Vector2.zero;
        _replaysListContainer = containerGo.transform;

        // Bottom Actions
        var saveCurrentBtn = CreateButton(_replaysManagerPanel.transform, "SaveCurrentBtn", "Uložit Aktuální Závod", new Color(0.12f, 0.52f, 0.38f, 0.95f), 15);
        var scRect = saveCurrentBtn.GetComponent<RectTransform>();
        scRect.anchorMin = new Vector2(0.05f, 0.03f);
        scRect.anchorMax = new Vector2(0.45f, 0.11f);
        scRect.offsetMin = Vector2.zero;
        scRect.offsetMax = Vector2.zero;
        saveCurrentBtn.onClick.AddListener(SaveCurrentRunReplay);

        var closeBtn = CreateButton(_replaysManagerPanel.transform, "CloseBtn", "Zavřít Archiv", new Color(0.25f, 0.28f, 0.35f, 0.95f), 15);
        var clRect = closeBtn.GetComponent<RectTransform>();
        clRect.anchorMin = new Vector2(0.55f, 0.03f);
        clRect.anchorMax = new Vector2(0.95f, 0.11f);
        clRect.offsetMin = Vector2.zero;
        clRect.offsetMax = Vector2.zero;
        closeBtn.onClick.AddListener(CloseReplaysManager);

        _replaysManagerPanel.SetActive(false);
    }

    private void UpdateReplayCameraButtonsUI()
    {
        if (_replayCamTvImg != null)
            _replayCamTvImg.color = _currentReplayCameraView == ReplayCameraView.BroadcastTV ? new Color(0.12f, 0.58f, 0.85f, 1f) : new Color(0.18f, 0.22f, 0.30f, 0.95f);
        if (_replayCamAthleteImg != null)
            _replayCamAthleteImg.color = _currentReplayCameraView == ReplayCameraView.AthleteFollow ? new Color(0.12f, 0.58f, 0.85f, 1f) : new Color(0.18f, 0.22f, 0.30f, 0.95f);
        if (_replayCamTrackImg != null)
            _replayCamTrackImg.color = _currentReplayCameraView == ReplayCameraView.TracksideRail ? new Color(0.12f, 0.58f, 0.85f, 1f) : new Color(0.18f, 0.22f, 0.30f, 0.95f);
    }

    private void CycleReplayPlaybackSpeed()
    {
        if (_replayPlaybackSpeed >= 0.9f)
        {
            _replayPlaybackSpeed = 0.20f; // Ultra Slow-Mo
        }
        else if (_replayPlaybackSpeed <= 0.25f)
        {
            _replayPlaybackSpeed = 0.50f; // Half Speed
        }
        else
        {
            _replayPlaybackSpeed = 1.0f;  // Normal Speed
        }

        if (!_isReplayPaused)
        {
            Time.timeScale = _replayPlaybackSpeed;
        }

        if (_replaySpeedLabel != null)
        {
            _replaySpeedLabel.text = $"{_replayPlaybackSpeed:F2}x";
        }
    }

    private void ToggleReplayPause()
    {
        _isReplayPaused = !_isReplayPaused;
        Time.timeScale = _isReplayPaused ? 0f : _replayPlaybackSpeed;
        if (_replayPauseLabel != null)
        {
            _replayPauseLabel.text = _isReplayPaused ? "PLAY" : "PAUZA";
        }
    }

    private void ShowFinishPanel(float finishTime)
    {
        if (_finishPanel != null)
        {
            _finishPanel.gameObject.SetActive(true);
        }
        ApplyFinishVisualIdentity();
        if (_finishText != null)
        {
            var splitSummary = $"Splits {FormatSplit(_splitTimes[0])} / {FormatSplit(_splitTimes[1])} / {FormatSplit(_splitTimes[2])} / {FormatSplit(_splitTimes[3])}";
            string discNameFs = _currentDiscipline?.Name ?? _state?.focusEvent ?? string.Empty;
            bool isFieldFs    = string.Equals(discNameFs, "Long Jump",   System.StringComparison.OrdinalIgnoreCase)
                             || string.Equals(discNameFs, "Triple Jump", System.StringComparison.OrdinalIgnoreCase)
                             || string.Equals(discNameFs, "lj",          System.StringComparison.OrdinalIgnoreCase)
                             || string.Equals(discNameFs, "tj",          System.StringComparison.OrdinalIgnoreCase);
            _finishText.text = RaceDisciplinePresentationService.BuildFinishSummary(GetCurrentDisciplineData(), _weatherLabel, _windMetersPerSecond, finishTime, _reactionTime, _peakSpeed, _bestTapCombo, splitSummary, _lastRaceReward, isFieldFs);
        }

        // Show Photo Finish Banner if tight finish
        if (_isLastRacePhotoFinish && _photoFinishBanner != null)
        {
            _photoFinishBanner.SetActive(true);
            if (_photoFinishMarginText != null)
            {
                if (_photoFinishMarginSeconds <= 0.005f)
                {
                    _photoFinishMarginText.text = "DEAD HEAT — TĚSNÝ NEROZHODNÝ DOBĚH (<0.01s)";
                    _photoFinishMarginText.color = new Color(0.98f, 0.82f, 0.22f, 1f);
                }
                else
                {
                    string sign = (_lastRaceReward?.Place ?? 1) == 1 ? "-" : "+";
                    _photoFinishMarginText.text = $"ROZDÍL: {sign}{_photoFinishMarginSeconds:F2}s ({_photoFinishMarginSeconds * 1000f:F0} ms)";
                    _photoFinishMarginText.color = (_lastRaceReward?.Place ?? 1) == 1
                        ? new Color(0.18f, 0.95f, 0.42f, 1f)
                        : new Color(0.98f, 0.52f, 0.18f, 1f);
                }
            }
            if (_photoFinishDetailText != null)
            {
                _photoFinishDetailText.text = $"Váš čas: {finishTime:F2}s  |  Soupeř: {_photoFinishOpponentTime:F2}s";
            }
        }
        else if (_photoFinishBanner != null)
        {
            _photoFinishBanner.SetActive(false);
        }

        if (_broadcastHudLayout.rootPanel != null)
        {
            string discNameFs = _currentDiscipline?.Name ?? _state?.focusEvent ?? string.Empty;
            bool isFieldFs    = string.Equals(discNameFs, "Long Jump",   System.StringComparison.OrdinalIgnoreCase)
                             || string.Equals(discNameFs, "Triple Jump", System.StringComparison.OrdinalIgnoreCase)
                             || string.Equals(discNameFs, "lj",          System.StringComparison.OrdinalIgnoreCase)
                             || string.Equals(discNameFs, "tj",          System.StringComparison.OrdinalIgnoreCase);

            var meet = GameDataProvider.FindMeet(_state.activeMeetId);
            var tier = meet != null ? meet.tier : "local";
            int placeVal = _lastRaceReward?.Place ?? 1;
            string medalVal = _lastRaceReward?.Medal ?? "";
            bool isPbVal = _lastRaceReward?.IsPersonalBest ?? false;

            if (isFieldFs)
            {
                RaceBroadcastHudService.ShowFieldEventFinishSummary(ref _broadcastHudLayout, placeVal, medalVal, isPbVal, tier, discNameFs);
            }
            else
            {
                RaceBroadcastHudService.ShowFinishSummary(ref _broadcastHudLayout, finishTime, placeVal, medalVal, isPbVal, tier, false);
            }

            if (_lastRaceReward != null && !string.IsNullOrEmpty(_lastRaceReward.CoachTip))
            {
                RaceBroadcastHudService.ShowCoachFeedback(ref _broadcastHudLayout, _lastRaceReward.CoachTip);
            }
        }
    }

    private void HideFinishPanel()
    {
        if (_finishPanel != null)
        {
            _finishPanel.gameObject.SetActive(false);
        }
        if (_photoFinishBanner != null)
        {
            _photoFinishBanner.SetActive(false);
        }
        if (_broadcastHudLayout.rootPanel != null)
        {
            RaceBroadcastHudService.HideRacePhaseMessages(ref _broadcastHudLayout);
        }
    }

    private void ApplyFinishVisualIdentity()
    {
        var medalColor = _lastRaceReward?.Medal switch
        {
            "Gold" => new Color(0.96f, 0.72f, 0.18f, 0.92f),
            "Silver" => new Color(0.74f, 0.80f, 0.88f, 0.92f),
            "Bronze" => new Color(0.74f, 0.48f, 0.26f, 0.92f),
            _ => new Color(0.08f, 0.82f, 0.98f, 0.88f)
        };
        var glowColor = _lastRaceReward?.IsPersonalBest == true
            ? new Color(0.24f, 0.92f, 0.62f, 0.28f)
            : new Color(0.08f, 0.82f, 0.98f, 0.24f);

        if (_finishMedalStripe != null)
        {
            _finishMedalStripe.color = medalColor;
        }

        if (_finishHeaderGlow != null)
        {
            _finishHeaderGlow.color = glowColor;
        }
    }

    private void StartFinishReplay()
    {
        if (_replayRecorder.Samples.Count == 0 || _replayGhostRoot == null || runnerRoot == null)
        {
            SetStatus("Replay unavailable");
            return;
        }

        _isPlayingCustomReplay = false;
        StartReplayWithRecorder(_replayRecorder, "Finish Replay");
    }

    private void StartReplayWithRecorder(RaceReplayRecorder recorder, string statusLabel)
    {
        if (recorder == null || recorder.Samples.Count == 0 || runnerRoot == null)
        {
            SetStatus("Replay unavailable");
            return;
        }

        _currentPlayback = new RaceReplayPlaybackService(recorder, runnerRoot);
        _currentPlayback.DeactivateOnStop = false;
        _currentPlayback.VisualOffset = Vector3.zero;
        _currentPlayback.PulseScaleAmplitude = 0f;
        _currentPlayback.Start();

        if (!_isPlayingCustomReplay && _pbRecorder.Samples.Count > 0)
        {
            _replayPlayback = new RaceReplayPlaybackService(_pbRecorder, _replayGhostRoot);
            _replayPlayback.VisualOffset = new Vector3(0.52f, 0f, 0f);
            _replayPlayback.PulseScaleAmplitude = 0.035f;
            _replayPlayback.Start();
        }
        else
        {
            _replayPlayback = null;
            if (_replayGhostRoot != null)
            {
                _replayGhostRoot.gameObject.SetActive(false);
            }
        }

        _replayPlaying = true;
        _replayTime = 0f;
        _isReplayPaused = false;
        _replayPlaybackSpeed = _isLastRacePhotoFinish ? 0.20f : 0.35f; // Slow-mo automatically on photo finish
        Time.timeScale = _replayPlaybackSpeed;

        if (_finishPanel != null) _finishPanel.gameObject.SetActive(false);
        if (_photoFinishBanner != null) _photoFinishBanner.SetActive(false);
        if (_replaysManagerPanel != null) _replaysManagerPanel.SetActive(false);

        if (_replayControlBar != null)
        {
            _replayControlBar.SetActive(true);
            UpdateReplayCameraButtonsUI();
            if (_replaySpeedLabel != null) _replaySpeedLabel.text = $"{_replayPlaybackSpeed:F2}x";
            if (_replayPauseLabel != null) _replayPauseLabel.text = "PAUZA";
        }

        SetStatus(statusLabel);

        bool isFieldReplay = _currentDiscipline != null &&
            (string.Equals(_currentDiscipline.Name, "Long Jump",  StringComparison.OrdinalIgnoreCase) ||
             string.Equals(_currentDiscipline.Name, "Triple Jump", StringComparison.OrdinalIgnoreCase));
        if (isFieldReplay)
        {
            bool replayIsPB = _state != null && FieldEventScoreboardService.GetPlayerBoard().bestMark > 0f &&
                              FieldEventScoreboardService.GetPlayerBoard().bestMark == _eventPersonalBest;
            _broadcastCam?.TriggerFieldEventReplay(replayIsPB);
        }
    }

    private void UpdateReplayPlayback()
    {
        if (_isReplayPaused)
        {
            UpdateRaceCamera(false);
            return;
        }

        _replayTime += Time.unscaledDeltaTime;
        bool playerPlaying = _currentPlayback != null && _currentPlayback.Tick(Time.deltaTime);
        _replayPlayback?.Tick(Time.deltaTime);

        if (!playerPlaying)
        {
            StopReplayPlayback();
            return;
        }
        UpdateRaceCamera(false);
    }

    private void StopReplayPlayback()
    {
        _replayPlaying = false;
        _isReplayPaused = false;
        _isPlayingCustomReplay = false;
        Time.timeScale = 1.0f;
        _currentPlayback?.Stop();
        _replayPlayback?.Stop();
        _currentPlayback = null;
        _replayPlayback = null;

        if (_replayControlBar != null)
        {
            _replayControlBar.SetActive(false);
        }

        if (_finishPanel != null)
        {
            _finishPanel.gameObject.SetActive(true);
        }
        if (_isLastRacePhotoFinish && _photoFinishBanner != null)
        {
            _photoFinishBanner.SetActive(true);
        }
        SetStatus("Replay complete");
    }

    // ── Replay Manager Actions ────────────────────────────────────────────────
    public void OpenReplaysManager()
    {
        if (_finishPanel != null) _finishPanel.gameObject.SetActive(false);
        if (_photoFinishBanner != null) _photoFinishBanner.SetActive(false);
        if (_replaysManagerPanel != null)
        {
            _replaysManagerPanel.SetActive(true);
            RefreshReplaysListUI();
        }
    }

    public void CloseReplaysManager()
    {
        if (_replaysManagerPanel != null) _replaysManagerPanel.SetActive(false);
        if (_finishPanel != null) _finishPanel.gameObject.SetActive(true);
        if (_isLastRacePhotoFinish && _photoFinishBanner != null) _photoFinishBanner.SetActive(true);
    }

    public void SaveCurrentRunReplay()
    {
        if (_replayRecorder == null || _replayRecorder.Samples.Count == 0)
        {
            if (_replaysStatusText != null) _replaysStatusText.text = "Žádný běh k uložení.";
            return;
        }

        string disc = _currentDiscipline?.Name ?? _state?.focusEvent ?? "100m";
        string savedId = SavedReplayManager.SaveReplay(
            disc,
            _elapsed,
            _reactionTime,
            _peakSpeed,
            runDistance,
            _replayRecorder.Samples,
            _isLastRacePhotoFinish,
            _photoFinishMarginSeconds);

        if (!string.IsNullOrEmpty(savedId))
        {
            SetStatus("Replay uložen");
            if (_replaysStatusText != null) _replaysStatusText.text = $"Záznam úspěšně uložen do archivu!";
            RefreshReplaysListUI();
        }
    }

    public void PlaySavedReplay(string replayId)
    {
        var data = SavedReplayManager.LoadReplay(replayId);
        if (data == null || data.samples == null || data.samples.Count == 0)
        {
            SetStatus("Replay se nepodařilo načíst.");
            return;
        }

        _customLoadedRecorder.LoadSamples(data.samples, data.metadata.raceDistanceMetres > 0f ? data.metadata.raceDistanceMetres : runDistance);
        _isPlayingCustomReplay = true;
        _isLastRacePhotoFinish = data.metadata.isPhotoFinish;
        _photoFinishMarginSeconds = data.metadata.photoFinishMargin;

        StartReplayWithRecorder(_customLoadedRecorder, $"Archiv: {data.metadata.customTitle}");
    }

    public void DeleteSavedReplay(string replayId)
    {
        if (SavedReplayManager.DeleteReplay(replayId))
        {
            if (_replaysStatusText != null) _replaysStatusText.text = "Záznam byl smazán.";
            RefreshReplaysListUI();
        }
    }

    private void RefreshReplaysListUI()
    {
        if (_replaysListContainer == null) return;

        // Clean up previous list items
        for (int i = _replaysListContainer.childCount - 1; i >= 0; i--)
        {
            Destroy(_replaysListContainer.GetChild(i).gameObject);
        }

        var replays = SavedReplayManager.GetSavedReplays();
        if (replays == null || replays.Count == 0)
        {
            if (_replaysStatusText != null) _replaysStatusText.text = "Archiv je prázdný. Uložte dokončený závod!";
            return;
        }

        if (_replaysStatusText != null) _replaysStatusText.text = $"Nalezeno {replays.Count} uložených záznamů.";

        int maxToShow = Mathf.Min(replays.Count, 6);
        float itemHeightNorm = 1.0f / maxToShow;

        for (int i = 0; i < maxToShow; i++)
        {
            var itemMeta = replays[i];
            string rId = itemMeta.id;

            var rowImg = CreatePanel(_replaysListContainer, $"ReplayRow_{i}", new Color(0.06f, 0.10f, 0.16f, 0.90f));
            var rowRect = rowImg.GetComponent<RectTransform>();
            rowRect.anchorMin = new Vector2(0.01f, 1.0f - (i + 1) * itemHeightNorm + 0.02f);
            rowRect.anchorMax = new Vector2(0.99f, 1.0f - i * itemHeightNorm - 0.02f);
            rowRect.offsetMin = Vector2.zero;
            rowRect.offsetMax = Vector2.zero;

            string pfTag = itemMeta.isPhotoFinish ? " [PHOTO FINISH]" : "";
            string labelText = $"{itemMeta.customTitle}{pfTag}";
            var label = CreateText(rowImg.transform, "Label", labelText, 14, TextAnchor.MiddleLeft);
            Stretch(label.rectTransform, 15f, 220f, 0f, 0f);
            label.color = itemMeta.isPhotoFinish ? new Color(0.98f, 0.82f, 0.22f, 1f) : Color.white;

            var playBtn = CreateButton(rowImg.transform, "PlayBtn", "Přehrát", new Color(0.12f, 0.52f, 0.85f, 1f), 13);
            var pRect = playBtn.GetComponent<RectTransform>();
            pRect.anchorMin = new Vector2(0.68f, 0.12f);
            pRect.anchorMax = new Vector2(0.82f, 0.88f);
            pRect.offsetMin = Vector2.zero;
            pRect.offsetMax = Vector2.zero;
            playBtn.onClick.AddListener(() => PlaySavedReplay(rId));

            var delBtn = CreateButton(rowImg.transform, "DelBtn", "Smazat", new Color(0.65f, 0.20f, 0.20f, 1f), 13);
            var dRect = delBtn.GetComponent<RectTransform>();
            dRect.anchorMin = new Vector2(0.84f, 0.12f);
            dRect.anchorMax = new Vector2(0.98f, 0.88f);
            dRect.offsetMin = Vector2.zero;
            dRect.offsetMax = Vector2.zero;
            delBtn.onClick.AddListener(() => DeleteSavedReplay(rId));
        }
    }
}
